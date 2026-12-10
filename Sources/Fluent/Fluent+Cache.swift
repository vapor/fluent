public import FluentKit
public import Vapor
#if canImport(FoundationEssentials)
public import FoundationEssentials
#else
public import Foundation
#endif

public struct FluentCache: Cache {
    let id: DatabaseID?
    let databases: Databases

    public init(id: DatabaseID? = nil, databases: Databases) {
        self.id = id
        self.databases = databases
    }

    public func get<T>(_ key: String, as type: T.Type) async throws -> T? where T : Decodable, T : Sendable {
        guard let entry = try await CacheEntry.query(on: self.databases.database(id: id))
            .filter(\.$key == key)
            .first() else {
            return nil
        }
        return try JSONDecoder().decode(T.self, from: Data(entry.value.utf8))
    }

    public func set<T>(_ key: String, to value: T?, expiresIn expirationTime: CacheExpirationTime?) async throws where T : Encodable, T : Sendable {
        if let value {
            let data = try JSONEncoder().encode(value)
            let entry = CacheEntry(
                key: key,
                value: String(decoding: data, as: UTF8.self)
            )
            try await entry.create(on: self.databases.database(id: id))
        } else {
            try await CacheEntry.query(on: self.databases.database(id: id)).filter(\.$key == key).delete()
        }
    }
}

public final class CacheEntry: Model, @unchecked Sendable {
    public static let schema: String = "_fluent_cache"

    struct Create: Migration {
        func prepare(on database: any Database) -> EventLoopFuture<Void> {
            database.schema("_fluent_cache")
                .id()
                .field("key", .string, .required)
                .field("value", .string, .required)
                .unique(on: "key")
                .create()
        }

        func revert(on database: any Database) -> EventLoopFuture<Void> {
            database.schema("_fluent_cache").delete()
        }
    }

    public static var migration: any Migration {
        Create()
    }

    @ID(key: .id)
    public var id: UUID?

    @Field(key: "key")
    public var key: String

    @Field(key: "value")
    public var value: String

    public init() {}

    public init(id: UUID? = nil, key: String, value: String) {
        self.key = key
        self.value = value
    }
}
