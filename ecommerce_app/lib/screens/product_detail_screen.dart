import 'package:flutter/material.dart';
import 'package:ecommerce_app/providers/cart_provider.dart'; // 1. ADD THIS
import 'package:provider/provider.dart'; // 2. ADD THIS
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:ecommerce_app/utils/image_helper.dart';
import 'package:ecommerce_app/main.dart'; // For pink theme colors

// 1. Change StatelessWidget to StatefulWidget (Module 14)
class ProductDetailScreen extends StatefulWidget {
  // 2. We will pass in the product's data (the map)
  final Map<String, dynamic> productData;
  // 3. We'll also pass the unique product ID (critical for 'Add to Cart' later)
  final String productId;

  // 4. The constructor takes both parameters
  const ProductDetailScreen({
    super.key,
    required this.productData,
    required this.productId,
  });

  @override
  // 2. Create the State class
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

// 3. Rename the main class to _ProductDetailScreenState and extend State
class _ProductDetailScreenState extends State<ProductDetailScreen> {
  // 4. ADD OUR NEW STATE VARIABLE FOR QUANTITY
  int _quantity = 1;

  // 5. Review state
  final TextEditingController _reviewController = TextEditingController();
  int _selectedRating = 0;
  bool _isSubmittingReview = false;
  bool _hasAlreadyReviewed =
      false; // Track if user has already submitted a review

  // 6. User role state
  String _userRole = 'user';
  final User? _currentUser = FirebaseAuth.instance.currentUser;

  // 7. Check if user has purchased this product
  bool _hasPurchasedProduct = false;
  bool _isCheckingPurchase = true;

  // 7.5. Product stock state
  int _productStock = 0;
  int _cartQuantity = 0; // Quantity already in cart

  // 1. ADD THIS FUNCTION - Check stock before incrementing
  void _incrementQuantity() {
    // Get current stock and cart quantity
    final availableStock = _productStock - _cartQuantity;
    if (_quantity < availableStock) {
      setState(() {
        _quantity++;
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Only $availableStock items available in stock'),
          backgroundColor: Colors.orange,
        ),
      );
    }
  }

  // 2. ADD THIS FUNCTION
  void _decrementQuantity() {
    // We don't want to go below 1
    if (_quantity > 1) {
      setState(() {
        _quantity--;
      });
    }
  }

  // 7.6. Fetch product stock and cart quantity
  Future<void> _fetchStockAndCartQuantity() async {
    try {
      // Get product stock
      final productDoc = await FirebaseFirestore.instance
          .collection('products')
          .doc(widget.productId)
          .get();

      if (productDoc.exists) {
        final data = productDoc.data() as Map<String, dynamic>;
        setState(() {
          _productStock = (data['stock'] ?? 0) as int;
        });
      }

      // Get quantity already in cart
      if (_currentUser != null) {
        final cartDoc = await FirebaseFirestore.instance
            .collection('userCarts')
            .doc(_currentUser!.uid)
            .get();

        if (cartDoc.exists) {
          final cartData = cartDoc.data();
          final cartItems = List<Map<String, dynamic>>.from(
            cartData?['cartItems'] ?? [],
          );

          final cartItem = cartItems.firstWhere(
            (item) => item['id'] == widget.productId,
            orElse: () => <String, dynamic>{},
          );

          setState(() {
            _cartQuantity = (cartItem['quantity'] ?? 0) as int;
            // Limit initial quantity to available stock
            final availableStock = _productStock - _cartQuantity;
            if (_quantity > availableStock && availableStock > 0) {
              _quantity = availableStock;
            } else if (availableStock <= 0) {
              _quantity = 0;
            }
          });
        }
      }
    } catch (e) {
      print('Error fetching stock: $e');
    }
  }

  // 6. Submit review function
  Future<void> _submitReview() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please log in to submit a review')),
      );
      return;
    }

    // Check if user has purchased the product (delivered order)
    if (!_hasPurchasedProduct) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'You can only review products you have purchased and received.',
          ),
          duration: Duration(seconds: 3),
        ),
      );
      return;
    }

    // Check if user has already reviewed this product - only allow one review
    if (_hasAlreadyReviewed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'You have already reviewed this product. You can only submit one review per product.',
          ),
          duration: Duration(seconds: 3),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    if (_selectedRating == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a rating')),
      );
      return;
    }

    setState(() {
      _isSubmittingReview = true;
    });

    try {
      // Double-check if user has already reviewed (prevent race conditions)
      final existingReviewQuery = await FirebaseFirestore.instance
          .collection('products')
          .doc(widget.productId)
          .collection('reviews')
          .where('userId', isEqualTo: user.uid)
          .limit(1)
          .get();

      if (existingReviewQuery.docs.isNotEmpty) {
        // User has already reviewed - prevent duplicate review
        setState(() {
          _isSubmittingReview = false;
          _hasAlreadyReviewed = true;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'You have already reviewed this product. You can only submit one review per product.',
              ),
              duration: Duration(seconds: 3),
              backgroundColor: Colors.orange,
            ),
          );
        }
        await _loadExistingReview(); // Load existing review to show it
        return;
      }

      // Create new review (only once per product)
      await FirebaseFirestore.instance
          .collection('products')
          .doc(widget.productId)
          .collection('reviews')
          .add({
        'userId': user.uid,
        'userEmail': user.email ?? 'Anonymous',
        'rating': _selectedRating,
        'comment': _reviewController.text.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });

      // Mark that user has now reviewed this product
      setState(() {
        _hasAlreadyReviewed = true;
      });

      // Update product average rating
      final reviewsSnapshot = await FirebaseFirestore.instance
          .collection('products')
          .doc(widget.productId)
          .collection('reviews')
          .get();

      if (reviewsSnapshot.docs.isNotEmpty) {
        double totalRating = 0;
        for (var doc in reviewsSnapshot.docs) {
          final rating = doc.data()['rating'];
          if (rating != null) {
            totalRating += (rating as int).toDouble();
          }
        }
        final averageRating = totalRating / reviewsSnapshot.docs.length;

        await FirebaseFirestore.instance
            .collection('products')
            .doc(widget.productId)
            .update({
          'averageRating': averageRating,
          'reviewCount': reviewsSnapshot.docs.length,
        });
      }

      // Don't reset form - keep the review visible so user can see/edit it
      setState(() {
        _isSubmittingReview = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Review submitted successfully! Your review will appear below.',
            ),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 3),
          ),
        );
      }

      // Reload existing review to ensure form is up to date
      await _loadExistingReview();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to submit review: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmittingReview = false;
        });
      }
    }
  }

  // 8. Fetch user role
  Future<void> _fetchUserRole() async {
    if (_currentUser == null) return;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(_currentUser!.uid)
          .get();

      if (doc.exists && doc.data() != null) {
        setState(() {
          _userRole = doc.data()!['role'] ?? 'user';
        });
      }
    } catch (e) {
      // Handle error silently or show a message
      print('Error fetching user role: $e');
    }
  }

  // 9. Check if user has purchased this product (delivered order)
  Future<void> _checkIfPurchased() async {
    if (_currentUser == null) {
      setState(() {
        _isCheckingPurchase = false;
        _hasPurchasedProduct = false;
      });
      return;
    }

    try {
      // Check if user is admin (read directly from Firestore)
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(_currentUser!.uid)
          .get();

      if (userDoc.exists) {
        final userData = userDoc.data();
        final role = userData?['role'] ?? 'user';

        // Admins can't purchase, so they can't review
        if (role == 'admin') {
          setState(() {
            _isCheckingPurchase = false;
            _hasPurchasedProduct = false;
          });
          return;
        }
      }

      // Query orders for this user with 'Delivered' status only
      // Users can only review products after order is delivered
      final deliveredOrdersSnapshot = await FirebaseFirestore.instance
          .collection('orders')
          .where('userId', isEqualTo: _currentUser!.uid)
          .where('status', isEqualTo: 'Delivered')
          .get();

      // Only check delivered orders
      final allOrderDocs = deliveredOrdersSnapshot.docs;

      // Check if any order contains this product
      bool hasPurchased = false;
      for (var orderDoc in allOrderDocs) {
        final orderData = orderDoc.data();
        final items = orderData['items'] as List<dynamic>? ?? [];

        for (var item in items) {
          final itemData = item as Map<String, dynamic>;
          // Try both 'id' and 'productId' fields for compatibility
          final productId =
              (itemData['id'] ?? itemData['productId']) as String?;

          if (productId != null && productId == widget.productId) {
            hasPurchased = true;
            break;
          }
        }
        if (hasPurchased) break;
      }

      setState(() {
        _hasPurchasedProduct = hasPurchased;
        _isCheckingPurchase = false;
      });

      // If user has purchased, check if they've already reviewed
      if (hasPurchased) {
        await _loadExistingReview();
      }
    } catch (e) {
      print('Error checking purchase status: $e');
      setState(() {
        _hasPurchasedProduct = false;
        _isCheckingPurchase = false;
      });
    }
  }

  // Load user's existing review if they've already reviewed
  Future<void> _loadExistingReview() async {
    if (_currentUser == null) return;

    try {
      final reviewsSnapshot = await FirebaseFirestore.instance
          .collection('products')
          .doc(widget.productId)
          .collection('reviews')
          .where('userId', isEqualTo: _currentUser!.uid)
          .limit(1)
          .get();

      if (reviewsSnapshot.docs.isNotEmpty) {
        final reviewData = reviewsSnapshot.docs.first.data();
        final rating = reviewData['rating'] as int? ?? 0;
        final comment = reviewData['comment'] as String? ?? '';

        setState(() {
          _selectedRating = rating;
          _reviewController.text = comment;
          _hasAlreadyReviewed = true; // Mark that user has already reviewed
        });
      } else {
        setState(() {
          _hasAlreadyReviewed = false; // User hasn't reviewed yet
        });
      }
    } catch (e) {
      print('Error loading existing review: $e');
      // Don't show error to user, just log it
    }
  }

  @override
  void initState() {
    super.initState();
    _initializeData();
  }

  Future<void> _initializeData() async {
    await _fetchUserRole();
    await _checkIfPurchased();
    await _fetchStockAndCartQuantity();
  }

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  // Helper method to build product image with placeholder
  Widget _buildProductImage(String imageUrl) {
    // Check if URL is empty or invalid
    if (imageUrl.isEmpty || !imageUrl.startsWith('http')) {
      return Container(
        width: double.infinity,
        height: 250,
        color: Colors.grey[200],
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.image_outlined, size: 80, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text(
              'No Image Available',
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Please update the product image URL',
              style: TextStyle(color: Colors.grey[500], fontSize: 12),
            ),
          ],
        ),
      );
    }

    // Try to load the image from URL with better error handling
    // Use ImageHelper to resize URL if possible (reduces download size)
    final urlToLoad = ImageHelper.getStandardizedProductImageUrl(imageUrl);

    return Container(
      width: double.infinity,
      height: 250,
      color: Colors.grey[50],
      child: Image.network(
        urlToLoad,
        fit: BoxFit.contain,
        // Reduce cache size for mobile devices (saves memory)
        cacheWidth: 400,
        cacheHeight: 400,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Container(
            width: double.infinity,
            height: 250,
            color: Colors.grey[100],
            child: Center(
              child: CircularProgressIndicator(
                value: loadingProgress.expectedTotalBytes != null
                    ? loadingProgress.cumulativeBytesLoaded /
                        loadingProgress.expectedTotalBytes!
                    : null,
              ),
            ),
          );
        },
        errorBuilder: (context, error, stackTrace) {
          return Container(
            width: double.infinity,
            height: 250,
            color: Colors.grey[200],
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.image_not_supported_outlined,
                  size: 80,
                  color: Colors.grey[400],
                ),
                const SizedBox(height: 16),
                Text(
                  'Image Not Available',
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'The image URL may be invalid or expired',
                  style: TextStyle(color: Colors.grey[500], fontSize: 12),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        },
        // Smooth fade-in animation
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded) return child;
          return AnimatedOpacity(
            opacity: frame == null ? 0 : 1,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
            child: child,
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 1. We now access productData using 'widget.'
    final String name = widget.productData['name'];
    final String description = widget.productData['description'] ?? '';
    final String imageUrl = widget.productData['imageUrl'] ?? '';
    final double price = (widget.productData['price'] ?? 0.0).toDouble();

    // 2. Get the CartProvider (same as before)
    final cart = Provider.of<CartProvider>(context, listen: false);

    // 2. The main screen widget
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        // 3. Show the product name in the top bar
        title: Text(name),
      ),
      // 4. This allows scrolling if the description is very long
      body: Stack(
        children: [
          // Content layer
          SingleChildScrollView(
            child: Column(
              // 5. Make children fill the width
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 6. The large product image
                _buildProductImage(imageUrl),

                // 8. A Padding widget to contain all the text
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 9. Product Name (large font)
                      Text(
                        name,
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),

                      // 10. Price (large font, different color)
                      Text(
                        '₱${price.toStringAsFixed(2)}',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w600,
                          color: kPink,
                        ),
                      ),
                      const SizedBox(height: 8),

                      // 11. Average rating display
                      StreamBuilder<DocumentSnapshot>(
                        stream: FirebaseFirestore.instance
                            .collection('products')
                            .doc(widget.productId)
                            .snapshots(),
                        builder: (context, snapshot) {
                          if (!snapshot.hasData) {
                            return const SizedBox.shrink();
                          }
                          final data =
                              snapshot.data!.data() as Map<String, dynamic>?;
                          final avgRating =
                              (data?['averageRating'] ?? 0.0) as double;
                          final reviewCount =
                              (data?['reviewCount'] ?? 0) as int;

                          if (reviewCount == 0) {
                            return const Text(
                              'No reviews yet',
                              style: TextStyle(color: Colors.grey),
                            );
                          }

                          return Row(
                            children: [
                              ...List.generate(5, (index) {
                                return Icon(
                                  index < avgRating.round()
                                      ? Icons.star
                                      : Icons.star_border,
                                  color: Colors.amber,
                                  size: 20,
                                );
                              }),
                              const SizedBox(width: 8),
                              Text(
                                '${avgRating.toStringAsFixed(1)} ($reviewCount ${reviewCount == 1 ? 'review' : 'reviews'})',
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 16),

                      // 11. A horizontal dividing line
                      const Divider(thickness: 1),
                      const SizedBox(height: 16),

                      // 12. The full description
                      if (description.isNotEmpty) ...[
                        Text(
                          'About this item',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          description,
                          style: const TextStyle(
                            fontSize: 16,
                            height: 1.5, // Adds line spacing for readability
                          ),
                        ),
                      ] else ...[
                        Text(
                          'About this item',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'No description available for this product.',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.grey[600],
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),

                      // 4. --- ADD THIS NEW SECTION (Module 14) ---
                      //    (before the "Add to Cart" button)
                      // Only show quantity selector for non-admin users
                      if (_userRole != 'admin')
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // 5. DECREMENT BUTTON
                            IconButton.filledTonal(
                              icon: const Icon(Icons.remove),
                              onPressed: _decrementQuantity,
                            ),

                            // 6. QUANTITY DISPLAY
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 20),
                              child: Text(
                                '$_quantity', // 7. Display our state variable
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),

                            // 8. INCREMENT BUTTON
                            IconButton.filled(
                              icon: const Icon(Icons.add),
                              onPressed: _incrementQuantity,
                            ),
                          ],
                        ),
                      if (_userRole != 'admin') const SizedBox(height: 20),
                      // --- END OF NEW SECTION ---

                      // 9. Find your "Add to Cart" button (only for non-admin users)
                      if (_userRole != 'admin')
                        StreamBuilder<DocumentSnapshot>(
                          stream: FirebaseFirestore.instance
                              .collection('products')
                              .doc(widget.productId)
                              .snapshots(),
                          builder: (context, productSnapshot) {
                            final currentStock = (productSnapshot.data?.data()
                                    as Map<String, dynamic>?)?['stock'] ??
                                0;
                            final availableStock = currentStock - _cartQuantity;
                            final canAddToCart = availableStock > 0 &&
                                _quantity > 0 &&
                                _quantity <= availableStock;

                            return ElevatedButton.icon(
                              onPressed: canAddToCart
                                  ? () async {
                                      // Capture ScaffoldMessenger before async gap
                                      final messenger =
                                          ScaffoldMessenger.of(context);

                                      // Check stock before adding
                                      if (_quantity > availableStock) {
                                        messenger.showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'Only $availableStock items available in stock',
                                            ),
                                            backgroundColor: Colors.red,
                                          ),
                                        );
                                        return;
                                      }

                                      // 10. --- THIS IS THE UPDATED LOGIC (Module 14) ---
                                      //    We now pass the _quantity from our state with stock check
                                      final success = await cart.addItem(
                                        widget.productId,
                                        name,
                                        price,
                                        _quantity, // 11. Pass the selected quantity
                                        availableStock: availableStock,
                                      );

                                      if (success) {
                                        // Update cart quantity
                                        setState(() {
                                          _cartQuantity += _quantity;
                                        });

                                        // 12. Update the SnackBar message
                                        if (mounted) {
                                          messenger.showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                'Added $_quantity x $name to cart!',
                                              ),
                                              duration:
                                                  const Duration(seconds: 2),
                                              backgroundColor: Colors.green,
                                            ),
                                          );
                                        }
                                      } else {
                                        // Show error if stock check failed
                                        if (mounted) {
                                          messenger.showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                'Only $availableStock items available in stock',
                                              ),
                                              backgroundColor: Colors.red,
                                            ),
                                          );
                                        }
                                      }
                                    }
                                  : null,
                              icon: const Icon(Icons.shopping_cart_outlined),
                              label: Text(
                                availableStock <= 0
                                    ? 'Out of Stock'
                                    : 'Add to Cart',
                              ),
                              style: ElevatedButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 16),
                                textStyle: const TextStyle(fontSize: 18),
                                backgroundColor:
                                    canAddToCart ? null : Colors.grey,
                              ),
                            );
                          },
                        )
                      else
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.orange[50],
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.orange[200]!),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.info_outline,
                                  color: Colors.orange[700]),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Admins cannot purchase products. Use Admin Panel to manage products.',
                                  style: TextStyle(
                                    color: Colors.orange[900],
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 30),

                      // 13. Reviews section
                      const Divider(thickness: 1),
                      const SizedBox(height: 16),
                      Text(
                        'Customer Reviews',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 16),

                      // 14. Write a review section
                      if (FirebaseAuth.instance.currentUser != null &&
                          _userRole != 'admin') ...[
                        Card(
                          elevation: 2,
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _hasAlreadyReviewed
                                      ? 'Your Review'
                                      : 'Write a Review',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleLarge
                                      ?.copyWith(fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 16),

                                // Show loading state while checking purchase status
                                if (_isCheckingPurchase)
                                  const Center(
                                    child: Padding(
                                      padding: EdgeInsets.all(16.0),
                                      child: CircularProgressIndicator(),
                                    ),
                                  )
                                // Show message if user has already reviewed
                                else if (_hasPurchasedProduct &&
                                    _hasAlreadyReviewed) ...[
                                  Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: Colors.green[50],
                                      borderRadius: BorderRadius.circular(12),
                                      border:
                                          Border.all(color: Colors.green[200]!),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.check_circle,
                                          color: Colors.green[700],
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            'You have already reviewed this product. You can only submit one review per product.',
                                            style: TextStyle(
                                              color: Colors.green[900],
                                              fontSize: 14,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  // Show existing review in read-only mode
                                  Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: Colors.grey[100],
                                      borderRadius: BorderRadius.circular(12),
                                      border:
                                          Border.all(color: Colors.grey[300]!),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            ...List.generate(5, (index) {
                                              return Icon(
                                                index < _selectedRating
                                                    ? Icons.star
                                                    : Icons.star_border,
                                                color: Colors.amber,
                                                size: 20,
                                              );
                                            }),
                                            const SizedBox(width: 8),
                                            Text(
                                              '$_selectedRating / 5',
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.grey[700],
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 12),
                                        Text(
                                          _reviewController.text.isEmpty
                                              ? 'No comment provided'
                                              : _reviewController.text,
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: Colors.grey[800],
                                            fontStyle:
                                                _reviewController.text.isEmpty
                                                    ? FontStyle.italic
                                                    : FontStyle.normal,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ]
                                // Show review form if user has purchased and hasn't reviewed yet
                                else if (_hasPurchasedProduct) ...[
                                  // Star rating selector
                                  Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: Colors.amber[50],
                                      borderRadius: BorderRadius.circular(12),
                                      border:
                                          Border.all(color: Colors.amber[200]!),
                                    ),
                                    child: Column(
                                      children: [
                                        const Text(
                                          'Rate this product:',
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        // Star rating buttons
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceEvenly,
                                          children: List.generate(5, (index) {
                                            final starNumber = index + 1;
                                            final isSelected =
                                                starNumber <= _selectedRating;
                                            return GestureDetector(
                                              onTap: () {
                                                setState(() {
                                                  _selectedRating = starNumber;
                                                });
                                              },
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.all(8),
                                                decoration: BoxDecoration(
                                                  color: isSelected
                                                      ? Colors.amber[100]
                                                      : Colors.transparent,
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                                child: Icon(
                                                  isSelected
                                                      ? Icons.star
                                                      : Icons.star_border,
                                                  color: Colors.amber[700],
                                                  size: 40,
                                                ),
                                              ),
                                            );
                                          }),
                                        ),
                                        const SizedBox(height: 12),
                                        if (_selectedRating > 0)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 16,
                                              vertical: 8,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.amber[200],
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                            ),
                                            child: Text(
                                              'You selected $_selectedRating star${_selectedRating == 1 ? '' : 's'}',
                                              style: TextStyle(
                                                color: Colors.amber[900],
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14,
                                              ),
                                            ),
                                          )
                                        else
                                          Text(
                                            'Tap a star to rate',
                                            style: TextStyle(
                                              color: Colors.grey[600],
                                              fontSize: 12,
                                              fontStyle: FontStyle.italic,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  const Text(
                                    'Write your review:',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  TextField(
                                    controller: _reviewController,
                                    decoration: const InputDecoration(
                                      hintText:
                                          'Share your experience with this product...',
                                      border: OutlineInputBorder(),
                                      contentPadding: EdgeInsets.all(12),
                                    ),
                                    maxLines: 4,
                                  ),
                                  const SizedBox(height: 16),
                                  SizedBox(
                                    width: double.infinity,
                                    child: _isSubmittingReview
                                        ? ElevatedButton(
                                            onPressed: null,
                                            style: ElevatedButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                vertical: 14,
                                              ),
                                            ),
                                            child: const Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                SizedBox(
                                                  height: 20,
                                                  width: 20,
                                                  child:
                                                      CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                  ),
                                                ),
                                                SizedBox(width: 12),
                                                Text('Submitting...'),
                                              ],
                                            ),
                                          )
                                        : ElevatedButton.icon(
                                            icon: const Icon(Icons.send),
                                            label: const Text('Submit Review'),
                                            style: ElevatedButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                vertical: 14,
                                              ),
                                              textStyle: const TextStyle(
                                                fontSize: 16,
                                              ),
                                            ),
                                            onPressed: _hasAlreadyReviewed
                                                ? null
                                                : _submitReview,
                                          ),
                                  ),
                                ]
                                // Show message if user hasn't purchased
                                else
                                  Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: Colors.blue[50],
                                      borderRadius: BorderRadius.circular(12),
                                      border:
                                          Border.all(color: Colors.blue[200]!),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.info_outline,
                                          color: Colors.blue[700],
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            'You can review this product after you complete an order. Please wait for your order to be marked as "Delivered" by the admin.',
                                            style: TextStyle(
                                              color: Colors.blue[900],
                                              fontSize: 14,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],

                      // 15. Display reviews
                      StreamBuilder<QuerySnapshot>(
                        stream: FirebaseFirestore.instance
                            .collection('products')
                            .doc(widget.productId)
                            .collection('reviews')
                            .orderBy('createdAt', descending: true)
                            .snapshots(),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState ==
                              ConnectionState.waiting) {
                            return const Center(
                                child: CircularProgressIndicator());
                          }
                          if (snapshot.hasError) {
                            return Text('Error: ${snapshot.error}');
                          }
                          if (!snapshot.hasData ||
                              snapshot.data!.docs.isEmpty) {
                            return const Text(
                              'No reviews yet. Be the first to review!',
                              style: TextStyle(color: Colors.grey),
                            );
                          }

                          return ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: snapshot.data!.docs.length,
                            itemBuilder: (context, index) {
                              final review = snapshot.data!.docs[index];
                              final reviewData =
                                  review.data() as Map<String, dynamic>;
                              final rating = reviewData['rating'] as int;
                              final comment =
                                  reviewData['comment'] as String? ?? '';
                              final userEmail =
                                  reviewData['userEmail'] as String? ??
                                      'Anonymous';
                              final createdAt =
                                  reviewData['createdAt'] as Timestamp?;

                              return Card(
                                margin: const EdgeInsets.only(bottom: 12),
                                child: Padding(
                                  padding: const EdgeInsets.all(12.0),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              userEmail,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                          ...List.generate(5, (i) {
                                            return Icon(
                                              i < rating
                                                  ? Icons.star
                                                  : Icons.star_border,
                                              color: Colors.amber,
                                              size: 16,
                                            );
                                          }),
                                        ],
                                      ),
                                      if (createdAt != null)
                                        Text(
                                          createdAt
                                              .toDate()
                                              .toString()
                                              .split(' ')[0],
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey,
                                          ),
                                        ),
                                      const SizedBox(height: 8),
                                      Text(comment),
                                    ],
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
