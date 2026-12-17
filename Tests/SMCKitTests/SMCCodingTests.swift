import Testing
@testable import SMCKit

@Suite("SMC value coding")
struct SMCCodingTests {
  @Test func floatRoundTrips() throws {
    let bytes = try #require(SMCCoding.encode(2317.5, type: "flt "))
    #expect(bytes.count == 4)
    #expect(SMCCoding.decode(bytes, type: "flt ") == 2317.5)
  }

  @Test func decodesSignedFixedPoint() {
    #expect(SMCCoding.decode([0x2F, 0x80], type: "sp78") == 47.5)
    #expect(SMCCoding.decode([0xFF, 0x00], type: "sp78") == -1)
  }

  @Test func decodesUnsignedFixedPoint() {
    #expect(SMCCoding.decode([0x24, 0x40], type: "fpe2") == 2320)
  }

  @Test func decodesBigEndianIntegers() {
    #expect(SMCCoding.decode([2], type: "ui8 ") == 2)
    #expect(SMCCoding.decode([0x0E, 0x10], type: "ui16") == 3600)
    #expect(SMCCoding.decode([0, 0, 0x0E, 0x25], type: "ui32") == 3621)
  }

  @Test func rejectsMismatchedSizeAndUnknownTypes() {
    #expect(SMCCoding.decode([1, 2, 3], type: "flt ") == nil)
    #expect(SMCCoding.decode([1, 2], type: "ui8 ") == nil)
    #expect(SMCCoding.decode([1, 2], type: "hex_") == nil)
    #expect(SMCCoding.encode(1, type: "hex_") == nil)
  }

  @Test func clampsIntegersWhenEncoding() {
    #expect(SMCCoding.encode(300, type: "ui8 ") == [255])
    #expect(SMCCoding.encode(-4, type: "ui8 ") == [0])
    #expect(SMCCoding.encode(0x1234, type: "ui16") == [0x12, 0x34])
  }

  @Test func convertsKeyCodes() {
    #expect(SMCCoding.code("F0Ac") == 0x4630_4163)
    #expect(SMCCoding.string(SMCCoding.code("TB0T")) == "TB0T")
  }
}
