public import FluentKit
public import Vapor

public protocol ModelAuthenticatable: Model, Authenticatable {
    static var usernameKey: KeyPath<Self, FieldProperty<Self, String>> { get }
    static var passwordHashKey: KeyPath<Self, FieldProperty<Self, String>> { get }
    func verify(password: String) async throws -> Bool
}

extension ModelAuthenticatable {
    public static func authenticator(
        database: DatabaseID? = nil,
        databases: Databases
    ) -> any RequestAuthenticator {
        ModelAuthenticator<Self>(database: database, databases: databases)
    }

    var _$username: FieldProperty<Self, String> {
        self[keyPath: Self.usernameKey]
    }

    var _$passwordHash: FieldProperty<Self, String> {
        self[keyPath: Self.passwordHashKey]
    }
}

private struct ModelAuthenticator<User>: BasicAuthenticator
    where User: ModelAuthenticatable
{
    public let database: DatabaseID?
    public let databases: Databases

    func authenticate(basic: BasicAuthorization, for request: Request) async throws {
        if let user = try await User.query(on: databases.database(id: database))
            .filter(\._$username == basic.username)
            .first() {
            guard try await user.verify(password: basic.password) else {
                return
            }
            request.auth.login(user)
        }
    }
}
