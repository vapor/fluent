public import FluentKit
public import Vapor
#if canImport(FoundationEssentials)
public import FoundationEssentials
#else
public import Foundation
#endif

public protocol ModelSessionAuthenticatable: Model, SessionAuthenticatable
    where Self.SessionID == Self.IDValue
{}

extension ModelSessionAuthenticatable {
    public var sessionID: SessionID {
        guard let id = self.id else {
            fatalError("Cannot persist unsaved model to session.")
        }
        return id
    }
}

extension Model where Self: SessionAuthenticatable, Self.SessionID == Self.IDValue {
    public static func sessionAuthenticator(
        _ databaseID: DatabaseID? = nil,
        databases: Databases
    ) -> any RequestAuthenticator {
        DatabaseSessionAuthenticator<Self>(databaseID: databaseID, databases: databases)
    }
}

public struct DatabaseSessions: SessionDriver {
    let databaseID: DatabaseID?
    let databases: Databases

    public init(databaseID: DatabaseID? = nil, databases: Databases) {
        self.databaseID = databaseID
        self.databases = databases
    }

    public func createSession(_ data: SessionData, for request: Request) async throws -> SessionID {
        let id = self.generateID()
        let record = SessionRecord(key: id, data: data)
        try await record.create(on: databases.database(id: databaseID))
        return id
    }

    public func readSession(_ sessionID: SessionID, for request: Request) async throws -> SessionData? {
        if let session = try await SessionRecord.query(on: databases.database(id: databaseID))
            .filter(\.$key == sessionID)
            .first() {
            return session.data
        } else {
            return nil
        }
    }

    public func updateSession(_ sessionID: SessionID, to data: SessionData, for request: Request) async throws -> SessionID {
        try await SessionRecord.query(on: databases.database(id: databaseID))
            .filter(\.$key == sessionID)
            .set(\.$data, to: data)
            .update()
        return sessionID
    }

    public func deleteSession(_ sessionID: SessionID, for request: Request) async throws {
        try await SessionRecord.query(on: databases.database(id: databaseID))
            .filter(\.$key == sessionID)
            .delete()
    }

    private func generateID() -> SessionID {
        var bytes = Data()
        for _ in 0..<32 {
            bytes.append(.random(in: .min ..< .max))
        }
        return .init(string: bytes.base64EncodedString())
    }
}

private struct DatabaseSessionAuthenticator<User>: SessionAuthenticator
where User: SessionAuthenticatable, User: Model, User.SessionID == User.IDValue {
    let databaseID: DatabaseID?
    let databases: Databases

    func authenticate(sessionID: User.SessionID, for request: Request) async throws {
        if let user = try await User.find(sessionID, on: databases.database(id: databaseID)) {
            request.auth.login(user)
        }
    }
}

public final class SessionRecord: Model, @unchecked Sendable {
    public static let schema = "_fluent_sessions"

    struct Create: Migration {
        func prepare(on database: any Database) -> EventLoopFuture<Void> {
            database.schema("_fluent_sessions")
                .id()
                .field("key", .string, .required)
                .field("data", .json, .required)
                .unique(on: "key")
                .create()
        }

        func revert(on database: any Database) -> EventLoopFuture<Void> {
            database.schema("_fluent_sessions").delete()
        }
    }

    public static var migration: any Migration {
        Create()
    }

    @ID(key: .id)
    public var id: UUID?

    @Field(key: "key")
    public var key: SessionID

    @Field(key: "data")
    public var data: SessionData

    public init() {}

    public init(id: UUID? = nil, key: SessionID, data: SessionData) {
        self.id = id
        self.key = key
        self.data = data
    }
}
