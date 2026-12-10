public import FluentKit
import Logging
import NIOPosix
import Synchronization

extension Databases {
    public enum Error: Swift.Error {
        case noDatabaseConfigured
    }

    /// Resolves a database and records queries in the supplied history, if any.
    public func database(
        id: DatabaseID? = nil,
        history: QueryHistory? = nil,
        pageSizeLimit: PageLimit? = nil
    ) throws(Error) -> any Database {
        guard
            let database = self.database(
                id,
                logger: Logger.current,
                on: MultiThreadedEventLoopGroup.singleton.any(),
                history: history,
                pageSizeLimit: pageSizeLimit.map(\.value) ?? Self.defaultPageSizeLimit?.value
            )
        else {
            throw Error.noDatabaseConfigured
        }
        return database
    }

    public func migrator(migrations: Migrations) -> Migrator {
        Migrator(databases: self, migrations: migrations, logger: Logger.current, on: MultiThreadedEventLoopGroup.singleton.any())
    }

    private static let _defaultPageSizeLimit: Mutex<PageLimit?> = .init(nil)

    public static var defaultPageSizeLimit: PageLimit? {
        get {
            _defaultPageSizeLimit.withLock { $0 }
        }
        set {
            _defaultPageSizeLimit.withLock { $0 = newValue }
        }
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
