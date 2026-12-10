import Fluent
import FluentKit
import Testing
import Vapor
import XCTFluent

@Suite
struct QueryHistoryTests {
    @Test
    func queryHistoryIsOptIn() async throws {
        let test = ArrayTestDatabase()
        let databases = test.makeDatabases()
        let history = QueryHistory()
        let recordingDatabase = try databases.database(history: history)
        let defaultDatabase = try databases.database()

        #expect(defaultDatabase.history == nil)

        test.append([])
        _ = try await Post.query(on: recordingDatabase).all()
        #expect(history.queries.map(\.schema) == [Post.schema])

        test.append([])
        _ = try await Post.query(on: defaultDatabase).all()
        #expect(history.queries.map(\.schema) == [Post.schema])
    }

    @Test
    func queryHistoryCanBeSharedAcrossHandles() async throws {
        let test = ArrayTestDatabase()
        let databases = test.makeDatabases()
        let history = QueryHistory()

        test.append([])
        _ = try await Post.query(on: databases.database(history: history)).all()

        test.append([])
        _ = try await Post.query(on: databases.database(id: .test, history: history)).all()

        #expect(history.queries.map(\.schema) == [Post.schema, Post.schema])
    }
}

private final class Post: Model, Content, Equatable, @unchecked Sendable {
    static func == (lhs: Post, rhs: Post) -> Bool {
        lhs.id == rhs.id && lhs.content == rhs.content
    }

    static var schema: String { "posts" }

    @ID(custom: .id)
    var id: Int?

    @Field(key: "content")
    var content: String

    init() {}

    init(id: Int? = nil, content: String) {
        self.id = id
        self.content = content
    }
}
