import Fluent
import Testing
import Vapor
import VaporTesting
import XCTFluent
import RoutingKit

@Suite
struct RepositoryTests {
    @Test
    func repositoryPatternStatic() async throws {
        try await withApp { app in
            let repository = TestPostRepository(posts: [
                Post(content: "a"),
                Post(content: "b")
            ])

            try await app.register(collection: PostController(repository: repository))

            try await app.testing { client in
                let res1 = try await client.get("posts")
                try await expectJSONEquals(res1.body.requireString(), repository.posts)

                repository.posts.append(Post(content: "c"))

                let res2 = try await client.get("posts")
                try await expectJSONEquals(res2.body.requireString(), repository.posts)
            }
        }
    }

    @Test
    func repositoryPatternDatabase() async throws {
        try await withApp { app in
            let test = ArrayTestDatabase()
            let databases = test.makeDatabases()

            try await app.register(collection: PostController(repository: DatabasePostRepository(databases: databases)))

            let posts: [Post] = [
                .init(id: 1, content: "a"),
                .init(id: 2, content: "b"),
            ]

            test.append([
                TestOutput(["id": 1, "content": "a"]),
                TestOutput(["id": 2, "content": "b"]),
            ])

            try await app.testing { client in
                let res = try await client.get("posts")
                try await expectJSONEquals(res.body.requireString(), posts)
            }
        }
    }
}

private struct PostController: RouteCollection, Sendable {
    let repository: any PostRepository

    func boot(routes: any RoutesBuilder) async throws {
        routes.get("posts", use: getAll)
    }

    @Sendable
    func getAll(req: Request) async throws -> [Post] {
        try await repository.all()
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

private class TestPostRepository: PostRepository, @unchecked Sendable {
    var posts: [Post]

    init(posts: [Post]) {
        self.posts = posts
    }

    func all() async throws -> [Post] { self.posts }
}

private struct DatabasePostRepository: PostRepository {
    let databases: Databases

    func all() async throws -> [Post] { try await Post.query(on: databases.database()).all() }
}

private protocol PostRepository: Sendable {
    func all() async throws -> [Post]
}
