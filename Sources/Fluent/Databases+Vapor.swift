public import FluentKit
import Logging
import NIOPosix

extension Databases {
    public enum Error: Swift.Error {
        case noDatabaseConfigured
    }

    public func database(id: DatabaseID? = nil) throws(Error) -> any Database {
        guard let database = self.database(id, logger: Logger.current, on: MultiThreadedEventLoopGroup.singleton.any()) else {
            throw Error.noDatabaseConfigured
        }
        return database
    }
}
