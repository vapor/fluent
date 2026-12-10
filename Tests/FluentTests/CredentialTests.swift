import Fluent
import Testing
import Vapor
import VaporTesting
import XCTFluent
import HTTPTypes
import Foundation
import RoutingKit

@Suite
struct CredentialTests {
    @Test
    func credentialsAuthentication() async throws {
        try await withApp { app in
            let testDB = ArrayTestDatabase()
            let databases = testDB.makeDatabases()
            app.middleware.use(app.sessionsMiddleware)
            let sessionRoutes = app.grouped(CredentialsUser.sessionAuthenticator(databases: databases))
            sessionRoutes.grouped(CredentialsUser.credentialsAuthenticator(databases: databases)).post("login") { req in
                guard req.auth.has(CredentialsUser.self) else {
                    throw Abort(.unauthorized)
                }
                return req.redirect(to: "/protected")
            }
            sessionRoutes.grouped(CredentialsUser.redirectMiddleware(path: "/login")).get("protected") { req in
                _ = try req.auth.require(CredentialsUser.self)
                return HTTPResponse.Status.ok
            }

            // Create user
            let password = "password-\(Int.random())"
            let testUser = CredentialsUser(id: UUID(), username: "user-\(Int.random())", password: password)
            testDB.append([TestOutput(testUser)])
            testDB.append([TestOutput(testUser)])
            testDB.append([TestOutput(testUser)])
            testDB.append([TestOutput(testUser)])

            // Test login
            let loginData = ModelCredentials(username: testUser.username, password: password)
            try await app.testing { client in
                let response = try await client.post("/login") { req in
                    try req.content.encode(loginData, as: .urlEncodedForm)
                }
                #expect(response.status == .seeOther)
                #expect(response.headers[.location] == "/protected")
                let sessionID = try #require(response.headers.setCookie?["vapor-session"]?.string)

                let protectedResponse = try await client.get("/protected") { req in
                    var cookies = HTTPCookies()
                    cookies["vapor-session"] = .init(string: sessionID)
                    req.headers.cookie = cookies
                }
                #expect(protectedResponse.status == .ok)
            }
        }
    }
}

final class CredentialsUser: Model, @unchecked Sendable {
    static let schema = "users"

    @ID(key: .id)
    var id: UUID?

    @Field(key: "username")
    var username: String

    @Field(key: "password")
    var password: String

    init() {}

    init(id: UUID? = nil, username: String, password: String) {
        self.id = id
        self.username = username
        self.password = password
    }
}

extension CredentialsUser: ModelCredentialsAuthenticatable {
    static var usernameKey: KeyPath<CredentialsUser, Field<String>> { \.$username }
    static var passwordHashKey: KeyPath<CredentialsUser, Field<String>> { \.$password }

    func verify(password: String) throws -> Bool {
        password == self.password
    }
}
extension CredentialsUser: ModelSessionAuthenticatable {}
