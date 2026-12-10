//public import FluentKit
//public import Vapor
//
//extension QueryBuilder {
//    public func paginate(
//        for request: Request
//    ) -> EventLoopFuture<Page<Model>> {
//        do {
//            let page = try request.query.decode(PageRequest.self)
//            return self.paginate(page)
//        } catch {
//            return request.eventLoop.makeFailedFuture(error)
//        }
//    }
//}
//
//extension Page: @retroactive Content, ResponseEncodable, RequestDecodable, AsyncResponseEncodable, AsyncRequestDecodable where T: Codable {}
