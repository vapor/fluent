public import FluentKit
public import Vapor

public protocol ModelTokenAuthenticatable: Model, Authenticatable {
    associatedtype User: Model & Authenticatable
    static var valueKey: KeyPath<Self, Field<String>> { get }
    static var userKey: KeyPath<Self, Parent<User>> { get }
    var isValid: Bool { get async throws }
}

extension ModelTokenAuthenticatable {
    public static func authenticator(
        database: DatabaseID? = nil,
        databases: Databases
    ) -> any RequestAuthenticator {
        ModelTokenAuthenticator<Self>(database: database, databases: databases)
    }

    var _$value: Field<String> {
        self[keyPath: Self.valueKey]
    }

    var _$user: Parent<User> {
        self[keyPath: Self.userKey]
    }
}

private struct ModelTokenAuthenticator<Token>: BearerAuthenticator
    where Token: ModelTokenAuthenticatable
{
    public typealias User = Token.User
    public let database: DatabaseID?
    public let databases: Databases

    func authenticate(bearer: BearerAuthorization, for request: Request) async throws {
        if let token = try await Token.query(on: databases.database(id: database))
            .filter(\._$value == bearer.token)
            .first() {
            guard try await token.isValid else {
                return try await token.delete(on: databases.database(id: database))
            }
            request.auth.login(token)
            let user = try await token._$user.get(on: databases.database(id: database))
            request.auth.login(user)
        }
    }
}
