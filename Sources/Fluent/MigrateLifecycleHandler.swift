public import Vapor
import NIOPosix
import Logging
public import FluentKit

public struct MigrateLifecycleHandler: LifecycleHandler {
    let databases: Databases
    let migrations: [any Migration]

    public init(databases: Databases, migrations: any Migration...) {
        self.databases = databases
        self.migrations = migrations
    }

    public func willBoot(_ application: Application) async throws {
        let migrations = Migrations()
        migrations.add(self.migrations)

        let migrator = Migrator(
            databases: databases,
            migrations: migrations,
            logger: Logger.current,
            on: MultiThreadedEventLoopGroup.singleton.any()
        )
        do {
            try await migrator.setupIfNeeded().get()
            try await migrator.prepareBatch().get()
        } catch {
            Logger.current.warning("Couldn't run migrations", metadata: ["error": "\(error)"])
        }
    }
}
