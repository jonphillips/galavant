import Foundation
import GalavantCapture
import PageImagesKit
import Testing

@Suite struct PageImagesParityTests {
  @Test("Body image extraction stays in parity with PageImagesKit")
  func bodyImageParity() throws {
    let pageURL = try #require(URL(string: "https://example.com/places/"))
    let html = """
      <html><head><style>.hero { background-image: url('style.jpg'); }</style></head>
      <body>
        <img data-src="lazy.jpg" data-original="original.jpg">
        <img srcset="small.jpg 1x, large.jpg 2x">
        <picture><source srcset="picture.webp 1x, picture-large.webp 2x"></picture>
        <div style="background-image: URL('inline.jpg')"></div>
        <div data-bg="background.jpg"></div>
        <noscript><img src="fallback.jpg"></noscript>
        <img src="logo.png"><img src="drawing.svg"><img src="1x1.png">
      </body></html>
      """
    // SwiftSoup's general img scan also sees the body noscript fallback.
    let images = PageParser.parse(html: html, sourceURL: pageURL).imageURLs
    #expect(images == PageImageCandidates.urls(inHTML: html, pageURL: pageURL))
    #expect(images.map(\.lastPathComponent) == [
      "lazy.jpg", "original.jpg", "fallback.jpg", "small.jpg", "picture.webp",
      "inline.jpg", "style.jpg", "background.jpg",
    ])
  }
}
