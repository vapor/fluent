import Fluent
import FluentKit
import NIOConcurrencyHelpers
import Testing
import Vapor
import VaporTesting
import XCTFluent
import Synchronization
import RoutingKit
import HTTPTypes

// Serialized to avoid issues with the page limit static var
@Suite(.serialized)
struct PaginationTests {
    @Test
    func pagination() async throws {
        try await withApp { app in
            let rows: Mutex<[TestOutput]> = .init([])
            rows.withLock { $0 = (1...1_000).map { TestOutput(["id": $0, "title": "Todo #\($0)"]) } }

            let test = CallbackTestDatabase { query in
                #expect(query.schema == "todos")
                var result: [TestOutput] = []
                rows.withLock {
                    if let limit = query.limits.first?.value, let offset = query.offsets.first?.value {
                        result = [TestOutput]($0[min(offset, $0.count - 1)..<min(offset + limit, $0.count)])
                    } else {
                        result = $0
                    }
                }

                return switch query.action {
                case .aggregate(_): [TestOutput([.aggregate: rows.withLock { $0.count }])]
                default: result
                }
            }
            let databases = test.makeDatabases()

            app.get("todos") { req -> Page<Todo> in
                try await Todo.query(on: databases.database()).paginate(for: req)
            }

            try await app.testing { client in
                let getRes = try await client.get("todos")
                let todos = try await getRes.content.decode(Page<Todo>.self)
                #expect(todos.items[0].id == 1)
                #expect(todos.items.count == 10)

                let invalidRes = try await client.get("todos?page=invalid")
                #expect(invalidRes.status == .badRequest)

                let page2Res = try await client.get("todos?page=2")
                #expect(page2Res.status == .ok)
                let page2Todos = try await page2Res.content.decode(Page<Todo>.self)
                #expect(page2Todos.items[0].id == 11)
                #expect(page2Todos.items.count == 10)

                let page2WithCount = try await client.get("todos?page=2&per=15")
                #expect(page2WithCount.status == .ok)
                let page2CountTodos = try await page2WithCount.content.decode(Page<Todo>.self)
                #expect(page2CountTodos.items[0].id == 16)
                #expect(page2CountTodos.items.count == 15)

                let page1000Res = try await client.get("todos?page=1000&per=1")
                #expect(page1000Res.status == .ok)
                let page1000Todos = try await page1000Res.content.decode(Page<Todo>.self)
                #expect(page1000Todos.items[0].id == 1000)
                #expect(page1000Todos.items.count == 1)

                let page1Res = try await client.get("todos?page=1&per=1")
                #expect(page1Res.status == .ok)
                let page1Todos = try await page1Res.content.decode(Page<Todo>.self)
                #expect(page1Todos.items[0].id == 1)
                #expect(page1Todos.items.count == 1)
            }
        }
    }

    @Test
    func paginationLimits() async throws {
        try await withApp { app in
            let rows = [
                TestOutput(["id": 1, "title": "a"]),
                TestOutput(["id": 2, "title": "b"]),
                TestOutput(["id": 3, "title": "c"]),
                TestOutput(["id": 4, "title": "d"]),
                TestOutput(["id": 5, "title": "e"]),
            ]

            let test = CallbackTestDatabase { query in
                #expect(query.schema == "todos")
                let result: [TestOutput]
                if let limit = query.limits.first?.value, let offset = query.offsets.first?.value {
                    result = [TestOutput](rows[min(offset, rows.count - 1)..<min(offset + limit, rows.count)])
                } else {
                    result = rows
                }
                return switch query.action {
                case .aggregate(_): [TestOutput([.aggregate: rows.count])]
                default: result
                }
            }
            let databases = test.makeDatabases()
            Databases.defaultPageSizeLimit = 4

            app.get("todos-request-limit") { req -> Page<Todo> in
                try await Todo.query(on: databases.database(pageSizeLimit: 2)).paginate(for: req)
            }

            app.get("todos-request-no-limit") { req -> Page<Todo> in
                return try await Todo.query(on: databases.database(pageSizeLimit: .noLimit)).paginate(for: req)
            }

            app.get("todos-request-app-limit") { req -> Page<Todo> in
                return try await Todo.query(on: databases.database(pageSizeLimit: nil)).paginate(for: req)
            }

            app.get("todos-app-limit") { req -> Page<Todo> in
                try await Todo.query(on: databases.database()).paginate(for: req)
            }

            try await app.testing { client in
                let requestCapRes = try await client.get("todos-request-limit?page=1&per=5")
                #expect(requestCapRes.status == .ok)
                let resCappedTodos = try await requestCapRes.content.decode(Page<Todo>.self)
                #expect(resCappedTodos.items.count == 2, "Should be capped by request-level limit.")

                let requsetNoCapRes = try await client.get("todos-request-no-limit?page=1&per=5")
                #expect(requsetNoCapRes.status == .ok)
                let resNoCappedTodos = try await requsetNoCapRes.content.decode(Page<Todo>.self)
                #expect(resNoCappedTodos.items.count == 5, "Request-level override should suspend app-level limit.")

                let inheritedLimitRes = try await client.get("todos-request-app-limit?page=1&per=5")
                #expect(inheritedLimitRes.status == .ok)
                let inheritedLimitTodos = try await inheritedLimitRes.content.decode(Page<Todo>.self)
                #expect(inheritedLimitTodos.items.count == 4, "An explicit nil should inherit the default limit.")

                let defaultLimitRes = try await client.get("todos-app-limit?page=1&per=5")
                #expect(defaultLimitRes.status == .ok)
                let defaultLimitTodos = try await defaultLimitRes.content.decode(Page<Todo>.self)
                #expect(defaultLimitTodos.items.count == 4, "An omitted limit should inherit the default limit.")
            }
        }
    }
}

extension DatabaseQuery.Limit {
    fileprivate var value: Int? {
        switch self {
        case .count(let count): count
        case .custom: nil
        }
    }
}

extension DatabaseQuery.Offset {
    fileprivate var value: Int? {
        switch self {
        case .count(let count): count
        case .custom: nil
        }
    }
}

private final class Todo: Model, Content, @unchecked Sendable {
    static let schema = "todos"

    @ID(custom: .id)
    var id: Int?

    @Field(key: "title")
    var title: String

    init() {}

    init(id: Int? = nil, title: String) {
        self.id = id
        self.title = title
    }
}
