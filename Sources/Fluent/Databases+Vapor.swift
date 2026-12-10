public import FluentKit
import Logging
import NIOPosix

extension Databases {
    public enum Error: Swift.Error {
        case noDatabaseConfigured
    }

    /// Resolves a database and records queries in the supplied history, if any.
    public func database(
        id: DatabaseID? = nil,
        history: QueryHistory? = nil
    ) throws(Error) -> any Database {
        guard
            let database = self.database(
                id,
                logger: Logger.current,
                on: MultiThreadedEventLoopGroup.singleton.any(),
                history: history
            )
        else {
            throw Error.noDatabaseConfigured
        }
        return database
    }

    public func migrator(migrations: Migrations) -> Migrator {
        Migrator(databases: self, migrations: migrations, logger: Logger.current, on: MultiThreadedEventLoopGroup.singleton.any())
    }
}

extension Migrator {
    /// Automatically runs forward migrations without confirmation.
    public func autoMigrate() async throws {
        try await setupIfNeeded().get()
        try await prepareBatch().get()
    }

    /// Automatically runs reverse migrations without confirmation.
    public func autoRevert() async throws {
        try await setupIfNeeded().get()
        try await revertAllBatches().get()
    }
}
