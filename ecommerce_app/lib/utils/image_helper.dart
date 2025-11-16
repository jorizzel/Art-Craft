/// Helper utility for standardizing product image sizes
class ImageHelper {
  // Standard product image dimensions
  static const int productImageWidth = 400;
  static const int productImageHeight = 400;
  static const double productImageAspectRatio = 1.0; // Square images

  /// Resizes image URL if the service supports it
  /// Returns the original URL if resizing is not supported
  static String resizeImageUrl(String imageUrl, {int? width, int? height}) {
    if (imageUrl.isEmpty || !imageUrl.startsWith('http')) {
      return imageUrl;
    }

    final w = width ?? productImageWidth;
    final h = height ?? productImageHeight;

    // Unsplash - supports w and h parameters
    if (imageUrl.contains('unsplash.com')) {
      // Extract the photo ID and add size parameters
      final uri = Uri.parse(imageUrl);
      if (uri.pathSegments.contains('photo')) {
        return '${uri.scheme}://${uri.host}${uri.path}?w=$w&h=$h&fit=crop';
      }
    }

    // Imgur - can resize with .jpg?size parameter
    if (imageUrl.contains('imgur.com')) {
      if (imageUrl.endsWith('.jpg') || imageUrl.endsWith('.png')) {
        return '$imageUrl?size=${w}x$h';
      }
    }

    // Cloudinary - supports resize transformations
    if (imageUrl.contains('cloudinary.com')) {
      // Insert resize transformation
      if (imageUrl.contains('/upload/')) {
        return imageUrl.replaceFirst(
          '/upload/',
          '/upload/w_$w,h_$h,c_fill/',
        );
      }
    }

    // For other services, return original URL
    // Admin should use services that support resizing or pre-size images
    return imageUrl;
  }

  /// Gets standardized product image URL
  static String getStandardizedProductImageUrl(String imageUrl) {
    return resizeImageUrl(imageUrl);
  }

  /// Validates if image URL is from a recommended service
  static bool isRecommendedImageService(String imageUrl) {
    if (imageUrl.isEmpty) return false;
    
    final recommendedServices = [
      'unsplash.com',
      'imgur.com',
      'cloudinary.com',
      'images.unsplash.com',
      'i.imgur.com',
    ];

    return recommendedServices.any((service) => imageUrl.contains(service));
  }

  /// Gets recommended image dimensions message
  static String getRecommendedDimensionsMessage() {
    return 'Recommended: ${productImageWidth}x${productImageHeight}px (Square, 1:1 ratio)';
  }
}

