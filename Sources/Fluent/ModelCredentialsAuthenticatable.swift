public import FluentKit
public import Vapor
import NIOPosix

public protocol ModelCredentialsAuthenticatable: Model, Authenticatable {
    static var usernameKey: KeyPath<Self, Field<String>> { get }
    static var passwordHashKey: KeyPath<Self, Field<String>> { get }
    func verify(password: String) async throws -> Bool
}

extension ModelCredentialsAuthenticatable {
    public static func credentialsAuthenticator(
        database: DatabaseID? = nil,
        databases: Databases
    ) -> any RequestAuthenticator {
        ModelCredentialsAuthenticator<Self>(database: database, databases: databases)
    }

    var _$username: Field<String> {
        self[keyPath: Self.usernameKey]
    }

    var _$passwordHash: Field<String> {
        self[keyPath: Self.passwordHashKey]
    }
}

public struct ModelCredentials: Content, Sendable {
    public let username: String
    public let password: String

    public init(username: String, password: String) {
        self.username = username
        self.password = password
    }
}

private struct ModelCredentialsAuthenticator<User>: CredentialsAuthenticator
where User: ModelCredentialsAuthenticatable {
    typealias Credentials = ModelCredentials

    public let database: DatabaseID?
    public let databases: Databases

    func authenticate(credentials: ModelCredentials, for request: Request) async throws {
        if let user = try await User.query(on: databases.database(id: database)).filter(\._$username == credentials.username).first() {
            guard try await user.verify(password: credentials.password) else {
                return
            }
            request.auth.login(user)
        }
    }
}
