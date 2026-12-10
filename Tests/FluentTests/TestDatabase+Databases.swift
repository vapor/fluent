import FluentKit
import XCTFluent
import NIOPosix

extension TestDatabase {
    func makeDatabases() -> Databases {
        let databases = Databases(threadPool: NIOThreadPool.singleton, on: MultiThreadedEventLoopGroup.singleton.any())
        databases.use(self.configuration, as: .init(string: "test"))
        return databases
    }
}
