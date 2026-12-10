import Fluent
import Testing
import Vapor
import VaporTesting
import XCTFluent
import Foundation

@Suite
struct CacheTests {
    @Test
    func cacheMigrationName() {
        #expect(CacheEntry.migration.name == "Fluent.CacheEntry.Create")
    }

    @Test
    func cacheGet() async throws {
        // Setup test db.
        let test = ArrayTestDatabase()
        let databases = test.makeDatabases()
        let migrations = Migrations()
        migrations.add(CacheEntry.migration)
        let servicesConfiguration = Application.ServiceConfiguration(cache: .provided(FluentCache(databases: databases)))

        try await withApp(services: servicesConfiguration) { app in
            // simulate cache miss
            test.append([])
            do {
                let foo = try await app.cache.get("foo", as: String.self)
                #expect(foo == nil)
            }

            // simulate cache hit
            test.append([TestOutput(["key": "foo", "value": #""bar""#])])
            do {
                let foo = try await app.cache.get("foo", as: String.self)
                #expect(foo == "bar")
            }
        }
    }

    @Test
    func cacheSet() async throws {
        // Setup test db.
        let test = CallbackTestDatabase { query in
            switch query.input[0] {
            case .dictionary(let dict):
                switch dict["value"] {
                case .bind(let value as String):
                    #expect(value == #""bar""#)
                default:
                    Issue.record("unexpected value")
                }
            default:
                Issue.record("unexpected input")
            }
            return [TestOutput(["id": UUID()])]
        }
        let databases = test.makeDatabases()
        let migrations = Migrations()
        migrations.add(CacheEntry.migration)
        let servicesConfiguration = Application.ServiceConfiguration(cache: .provided(FluentCache(databases: databases)))

        try await withApp(services: servicesConfiguration) { app in
            try await app.cache.set("foo", to: "bar", expiresIn: nil)
        }
    }
}
