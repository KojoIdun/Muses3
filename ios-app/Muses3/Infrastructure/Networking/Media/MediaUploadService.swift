//
//  MediaUploadService.swift
//  Muses3
//
//  Role in the system
//  ------------------
//  Handles the direct-to-S3 PUT upload step of the media pipeline.
//
//  The backend generates a presigned PUT URL (via POST /media/presigned-upload) and
//  returns it to the client. This service takes that URL, a UIImage, and performs the
//  actual HTTP PUT to S3. Raw bytes never pass through the app server.
//
//  This is intentionally separate from VaporAPIClient because the PUT target is S3
//  (an external URL), not the app backend. Keeping it separate means:
//    • VaporAPIClient stays focused on the app's own API surface.
//    • S3's URL format, auth headers, and error behavior are isolated here.
//    • Future changes (e.g. progress reporting, retry policy) happen only in this file.
//
//  Security notes
//  --------------
//    • The presigned URL already contains the AWS Signature V4 signature. No additional
//      auth headers are needed or allowed.
//    • Content-Type MUST match exactly what was requested from the backend. The signature
//      is computed over the Content-Type header, so a mismatch causes a 403 from S3.
//    • Image data is compressed to JPEG before upload (quality 0.85) to keep file sizes
//      reasonable. The max is enforced by the S3 bucket policy (see AppConfig.Storage on
//      the server side).
//
//  Usage
//  -----
//    let service = MediaUploadService()
//    try await service.upload(image: renderedUIImage, to: presignedURL, contentType: "image/jpeg")
//
//  Future extensions
//  -----------------
//    • Progress reporting: replace `upload(data:request:)` with a URLSession delegate
//      approach and expose a `Progress` object.
//    • Retry: wrap the PUT call in exponential backoff for transient S3 errors.
//    • Multiple variants: call S3 once per variant (thumbnail, full-res) in parallel.

import Foundation
import UIKit

/// Uploads a UIImage directly to an S3 presigned PUT URL.
///
/// This service has no state. Create an instance where needed or treat it as a
/// static-like helper — both patterns are fine because it holds no mutable properties.
struct MediaUploadService {

    // MARK: - Constants

    /// JPEG compression quality used when encoding UIImage for upload.
    /// 0.85 balances file size and visual quality for profile photos.
    private let jpegCompressionQuality: CGFloat = 0.85

    // MARK: - Public API

    /// Compresses a UIImage to JPEG and uploads it to the provided presigned S3 PUT URL.
    ///
    /// - Parameters:
    ///   - image:       The rendered profile photo UIImage (already cropped/sized by the view).
    ///   - presignedURL: The S3 presigned PUT URL returned by the backend.
    ///   - contentType:  Must be "image/jpeg" — must match what was requested from the backend.
    ///
    /// - Throws:
    ///   - `MediaUploadError.compressionFailed` if UIImage → JPEG conversion fails.
    ///   - `MediaUploadError.uploadFailed` if the S3 PUT returns a non-2xx status.
    ///   - URLSession errors for network failures.
    func upload(
        image: UIImage,
        to presignedURL: URL,
        contentType: String
    ) async throws {
        // Compress to JPEG. HEIC/PNG are converted at this point regardless of original format
        // because the presigned URL was requested with "image/jpeg" content type.
        guard let imageData = image.jpegData(compressionQuality: jpegCompressionQuality) else {
            throw MediaUploadError.compressionFailed
        }

        var request = URLRequest(url: presignedURL)
        request.httpMethod = "PUT"
        // Content-Type must match the header that was embedded in the AWS Signature V4
        // when the presigned URL was generated. A mismatch causes S3 to return 403.
        request.setValue(contentType, forHTTPHeaderField: "Content-Type")
        // Content-Length is required by some S3-compatible services (e.g. MinIO).
        request.setValue("\(imageData.count)", forHTTPHeaderField: "Content-Length")

        let (_, response) = try await URLSession.shared.upload(for: request, from: imageData)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw MediaUploadError.uploadFailed(statusCode: -1)
        }

        // S3 returns 200 on successful PUT. Any other 2xx is also acceptable.
        guard (200..<300).contains(httpResponse.statusCode) else {
            throw MediaUploadError.uploadFailed(statusCode: httpResponse.statusCode)
        }
    }
}

// MARK: - MediaUploadError

/// Errors thrown by MediaUploadService.
enum MediaUploadError: LocalizedError {

    /// UIImage could not be converted to JPEG data. Usually indicates a corrupt or zero-size image.
    case compressionFailed

    /// S3 returned a non-2xx HTTP status code.
    /// Common causes: 403 → content-type mismatch or expired URL; 400 → missing headers.
    case uploadFailed(statusCode: Int)

    var errorDescription: String? {
        switch self {
        case .compressionFailed:
            return "Could not prepare the photo for upload. Please try a different photo."
        case .uploadFailed(let code):
            return "Photo upload failed (status \(code)). Please try again."
        }
    }
}
