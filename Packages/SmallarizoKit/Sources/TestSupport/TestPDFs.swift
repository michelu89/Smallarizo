import CoreGraphics
import CoreText
import Foundation

public enum TestPDFs {
    public static func write(
        to url: URL, pages: Int = 2, imagePixels: Int = 2400,
        userPassword: String? = nil, ownerPassword: String? = nil, duplicateImage: Bool = false
    ) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        var info: [CFString: Any] = [kCGPDFContextTitle: "Smallarizo Test", kCGPDFContextCreator: "Smallarizo Tests"]
        if let userPassword {
            info[kCGPDFContextUserPassword] = userPassword
            info[kCGPDFContextOwnerPassword] = ownerPassword ?? userPassword
            info[kCGPDFContextEncryptionKeyLength] = 128
        }
        var box = CGRect(x: 0, y: 0, width: 595, height: 842)
        guard let context = CGContext(url as CFURL, mediaBox: &box, info as CFDictionary) else {
            throw CocoaError(.fileWriteUnknown)
        }
        let photo = TestImages.photo(width: imagePixels, height: imagePixels * 2 / 3, noise: 20)
        let font = CTFontCreateWithName("Helvetica" as CFString, 12, nil)
        for page in 0..<pages {
            context.beginPDFPage(nil)
            for line in 0..<20 {
                let text = "Seite \(page + 1), Zeile \(line + 1): Smallarizo verkleinert nur Bilder, nie den Text."
                let attributed = CFAttributedStringCreate(nil, text as CFString, [kCTFontAttributeName: font] as CFDictionary)!
                context.textPosition = CGPoint(x: 50, y: 790 - CGFloat(line) * 16)
                CTLineDraw(CTLineCreateWithAttributedString(attributed), context)
            }
            context.draw(photo, in: CGRect(x: 117, y: 120, width: 360, height: 240))
            if duplicateImage {
                context.draw(photo, in: CGRect(x: 117, y: 380, width: 120, height: 80))
            }
            context.endPDFPage()
        }
        context.closePDF()
    }

    public static func writeSigned(to url: URL) throws {
        var objects: [String] = [
            "<< /Type /Catalog /Pages 2 0 R /AcroForm << /Fields [4 0 R] /SigFlags 3 >> >>",
            "<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
            "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 200 200] /Annots [4 0 R] >>",
            "<< /FT /Sig /T (Unterschrift) /Type /Annot /Subtype /Widget /Rect [0 0 0 0] /P 3 0 R /V 5 0 R >>",
            "<< /Type /Sig /Filter /Adobe.PPKLite /SubFilter /adbe.pkcs7.detached /ByteRange [0 10 20 10] /Contents <00> >>",
        ]
        objects = objects.enumerated().map { "\($0.offset + 1) 0 obj\n\($0.element)\nendobj\n" }
        var pdf = "%PDF-1.7\n"
        var offsets: [Int] = []
        for object in objects {
            offsets.append(pdf.utf8.count)
            pdf += object
        }
        let xref = pdf.utf8.count
        pdf += "xref\n0 \(objects.count + 1)\n0000000000 65535 f \n"
        for offset in offsets { pdf += String(format: "%010d 00000 n \n", offset) }
        pdf += "trailer\n<< /Size \(objects.count + 1) /Root 1 0 R >>\nstartxref\n\(xref)\n%%EOF\n"
        try Data(pdf.utf8).write(to: url)
    }
}
