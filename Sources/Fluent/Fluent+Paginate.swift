public import FluentKit
public import Vapor

extension QueryBuilder {
    public func paginate(
        for request: Request
    ) async throws -> Page<Model> {
        let page = try request.query.decode(PageRequest.self)
        // Need to use .get() here to bypass the NINS requirements
        // as the async function in FluentKit is @concurrent. That should
        // be fixed in the next release
        return try await self.paginate(page).get()
    }
}

extension Page: @retroactive Content, ResponseEncodable, RequestDecodable where T: Codable {}
