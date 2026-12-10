import Fluent
import Testing
import Vapor
import VaporTesting
import XCTFluent
import Foundation
import HTTPTypes
import RoutingKit

@Suite
struct SessionTests {
    @Test
    func sessionMigrationName() {
        #expect(SessionRecord.migration.name == "Fluent.SessionRecord.Create")
    }

    @Test
    func sessions() async throws {
        let test = ArrayTestDatabase()
        let databases = test.makeDatabases()
        let migrations = Migrations()
        migrations.add(SessionRecord.migration)
        let servicesConfiguration = Application.ServiceConfiguration(sessionDriver: .provided(DatabaseSessions(databases: databases)))

        try await withApp(services: servicesConfiguration) { app in
            app.middleware.use(app.sessionsMiddleware)

            // Setup routes.
            app.get("set", ":value") { req -> HTTPResponse.Status in
                req.session.data["name"] = req.parameters.get("value")
                return .ok
            }
            app.get("get") { req -> String in
                req.session.data["name"] ?? "n/a"
            }
            app.get("del") { req -> HTTPResponse.Status in
                req.session.destroy()
                return .ok
            }

            // Add single query output with empty row.
            test.append([TestOutput()])
            // Store session id.
            var sessionID: String?

            try await app.testing { client in
                let setResponse = try await client.get("/set/vapor")
                sessionID = setResponse.headers.setCookie?["vapor-session"]?.string
                #expect(setResponse.status == .ok)

                // Add single query output with session data for session read.
                test.append([TestOutput([
                    "id": UUID(),
                    "key": SessionID(string: sessionID!),
                    "data": SessionData(initialData: ["name": "vapor"]),
                ])])
                // Add empty query output for session update.
                test.append([])
                let getResponse = try await client.get("/get") { req in
                    var cookies = HTTPCookies()
                    cookies["vapor-session"] = .init(string: sessionID!)
                    req.headers.cookie = cookies
                }
                #expect(getResponse.status == .ok)
                try #expect(await getResponse.body.requireString() == "vapor")
            }
        }
    }
}

//final class User: Model, @unchecked Sendable {
//    static let schema = "users"
//
//    @ID(key: .id)
//    var id: UUID?
//
//    @Field(key: "name")
//    var name: String
//
//    init() {}
//
//    init(id: UUID? = nil, name: String) {
//        self.id = id
//        self.name = name
//    }
//}
//
//extension User: ModelSessionAuthenticatable {}
