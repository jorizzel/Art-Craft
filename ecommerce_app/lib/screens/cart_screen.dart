import 'package:ecommerce_app/providers/cart_provider.dart';
import 'package:ecommerce_app/screens/payment_screen.dart'; // 1. Import PaymentScreen (Module 16)
import 'package:ecommerce_app/utils/image_helper.dart'; // Import ImageHelper for image handling
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:ecommerce_app/main.dart'; // For pink theme colors

// 2. Changed to StatefulWidget to track selected items
class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  // Track which items are currently selected (multiple selection)
  Set<String> _selectedItemIds = {};

  @override
  Widget build(BuildContext context) {
    // 3. Check if user is admin
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      // Safety check: Prevent admins from accessing cart
      return FutureBuilder<DocumentSnapshot>(
        future: FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Scaffold(
              backgroundColor: Theme.of(context).scaffoldBackgroundColor,
              body: const Center(child: CircularProgressIndicator()),
            );
          }

          if (snapshot.hasData && snapshot.data!.exists) {
            final userData = snapshot.data!.data() as Map<String, dynamic>;
            final role = userData['role'] ?? 'user';

            if (role == 'admin') {
              return Scaffold(
                backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                appBar: AppBar(title: const Text('Your Cart')),
                body: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.block, size: 64, color: kPink),
                        const SizedBox(height: 16),
                        Text(
                          'Admins cannot purchase products',
                          style: Theme.of(context).textTheme.titleLarge,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Please use the Admin Panel to manage products.',
                          style: Theme.of(context).textTheme.bodyMedium,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }
          }

          // Continue with normal cart screen for non-admin users
          return _buildCartScreen(context);
        },
      );
    }

    // If not logged in, show normal cart (will be empty anyway)
    return _buildCartScreen(context);
  }

  Widget _buildCartScreen(BuildContext context) {
    // 3. We listen: true, so the list and total update
    final cart = Provider.of<CartProvider>(context);

    // Calculate totals based on selected items (multiple selection)
    double selectedSubtotal = 0.0;
    double selectedVat = 0.0;
    double selectedTotal = 0.0;

    if (_selectedItemIds.isNotEmpty) {
      // Calculate totals for all selected items
      for (var item in cart.items) {
        if (_selectedItemIds.contains(item.id)) {
          selectedSubtotal += item.price * item.quantity;
        }
      }
      selectedVat = selectedSubtotal * 0.12;
      selectedTotal = selectedSubtotal + selectedVat;
    }
    // If no items are selected, totals remain 0.0

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Your Cart'),
      ),
      body: Stack(
        children: [
          // Content layer
          Column(
            children: [
              // 2. The ListView is the same
          Expanded(
                // 3. If cart is empty, show a message
            child: cart.items.isEmpty
                ? const Center(child: Text('Your cart is empty.'))
                : ListView.builder(
              itemCount: cart.items.length,
              itemBuilder: (context, index) {
                final cartItem = cart.items[index];
                          final isSelected = _selectedItemIds.contains(cartItem.id);

                          // 4. A ListTile with hover/selection effect
                          return Container(
                            margin: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? kPink.withOpacity(0.1)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                              border: isSelected
                                  ? Border.all(
                                      color: kPink.withOpacity(0.5),
                                      width: 2,
                                    )
                                  : null,
                            ),
                            child: Row(
                              children: [
                                // Checkbox for selection
                                Padding(
                                  padding: const EdgeInsets.only(left: 8.0),
                                  child: Checkbox(
                                    value: isSelected,
                                    onChanged: (bool? value) {
                                      setState(() {
                                        if (value == true) {
                                          _selectedItemIds.add(cartItem.id);
                                        } else {
                                          _selectedItemIds.remove(cartItem.id);
                                        }
                                      });
                                    },
                                    activeColor: kPink,
                                  ),
                                ),
                                // Expanded ListTile
                                Expanded(
                                  child: ListTile(
                                    onTap: () {
                                      // Toggle selection when item is clicked (multiple selection)
                                      setState(() {
                                        if (isSelected) {
                                          _selectedItemIds.remove(cartItem.id);
                                        } else {
                                          _selectedItemIds.add(cartItem.id);
                                        }
                                      });
                                    },
                                    leading: StreamBuilder<DocumentSnapshot>(
                                      stream: FirebaseFirestore.instance
                                          .collection('products')
                                          .doc(cartItem.id)
                                          .snapshots(),
                                      builder: (context, productSnapshot) {
                                        // Get image URL from product document
                                        final imageUrl =
                                            (productSnapshot.data?.data()
                                                    as Map<String, dynamic>?)?['imageUrl'] ??
                                                '';

                                        // If we have a valid image URL, show the image
                                        if (imageUrl.isNotEmpty &&
                                            imageUrl.startsWith('http')) {
                                          return ClipRRect(
                                            borderRadius: BorderRadius.circular(8),
                                            child: Image.network(
                                              ImageHelper.getStandardizedProductImageUrl(
                                                imageUrl,
                                              ),
                                              width: 56,
                                              height: 56,
                                              fit: BoxFit.cover,
                                              errorBuilder:
                                                  (context, error, stackTrace) {
                                                // Fallback to letter if image fails to load
                                                return CircleAvatar(
                                                  radius: 28,
                                                  backgroundColor: isSelected
                                                      ? kPink.withOpacity(0.3)
                                                      : kPink,
                                                  child: Text(
                                                    cartItem.name[0]
                                                        .toUpperCase(),
                                                    style: TextStyle(
                                                      color: Colors.white,
                                                      fontWeight: isSelected
                                                          ? FontWeight.bold
                                                          : FontWeight.normal,
                                                      fontSize: 20,
                                                    ),
                                                  ),
                                                );
                                              },
                                              loadingBuilder: (context, child, loadingProgress) {
                                                if (loadingProgress == null)
                                                  return child;
                                                // Show loading indicator while image loads
                                                return Container(
                                                  width: 56,
                                                  height: 56,
                                                  decoration: BoxDecoration(
                                                    color: Colors.grey[200],
                                                    borderRadius:
                                                        BorderRadius.circular(8),
                                                  ),
                                                  child: Center(
                                                    child: CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      value:
                                                          loadingProgress
                                                                  .expectedTotalBytes !=
                                                              null
                                                          ? loadingProgress
                                                                    .cumulativeBytesLoaded /
                                                                loadingProgress
                                                                    .expectedTotalBytes!
                                                          : null,
                                                    ),
                                                  ),
                                                );
                                              },
                                            ),
                                          );
                                        }

                                        // Fallback to letter if no image URL
                                        return CircleAvatar(
                                          radius: 28,
                                          backgroundColor: isSelected
                                              ? kPink.withOpacity(0.3)
                                              : kPink,
                                          child: Text(
                                            cartItem.name[0].toUpperCase(),
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontWeight: isSelected
                                                  ? FontWeight.bold
                                                  : FontWeight.normal,
                                              fontSize: 20,
                                            ),
                                          ),
                                        );
                                      },
                  ),
                                    title: Text(
                                      cartItem.name,
                                      style: TextStyle(
                                        fontWeight: isSelected
                                            ? FontWeight.bold
                                            : FontWeight.normal,
                                        color: isSelected ? kPink : null,
                                      ),
                                    ),
                                    subtitle: Row(
                                      children: [
                                        const Text('Qty: '),
                                        // Decrease button (-)
                                        IconButton(
                                          icon: Container(
                                            decoration: BoxDecoration(
                                              color: Colors.grey[200],
                                              borderRadius: BorderRadius.circular(8),
                                              border: Border.all(
                                                color: isSelected
                                                    ? kPink.withOpacity(0.5)
                                                    : Colors.grey[400]!,
                                                width: 1,
                                              ),
                                            ),
                                            child: const Icon(
                                              Icons.remove,
                                              size: 18,
                                              color: Colors.black87,
                                            ),
                                          ),
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(
                                            minWidth: 32,
                                            minHeight: 32,
                                          ),
                                          onPressed: () {
                                            cart.decreaseQuantity(cartItem.id);
                                          },
                                        ),
                                        // Quantity display
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                          ),
                                          child: Text(
                                            '${cartItem.quantity}',
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold,
                                              color: isSelected ? kPink : Colors.black87,
                                            ),
                                          ),
                                        ),
                                        // Increase button (+)
                                        StreamBuilder<DocumentSnapshot>(
                                          stream: FirebaseFirestore.instance
                                              .collection('products')
                                              .doc(cartItem.id)
                                              .snapshots(),
                                          builder: (context, productSnapshot) {
                                            // Get current stock from product document
                                            final productStock = (productSnapshot.data?.data()
                                                    as Map<String, dynamic>?)?['stock'] ??
                                                0;
                                            
                                            // Convert to int if it's not already
                                            final int currentStock = productStock is int
                                                ? productStock
                                                : int.tryParse(productStock.toString()) ?? 0;
                                            
                                            // Button is enabled only if cart quantity is less than available stock
                                            final canIncrease = currentStock > 0 && 
                                                cartItem.quantity < currentStock;

                                            return IconButton(
                                              icon: Container(
                                                decoration: BoxDecoration(
                                                  color: canIncrease
                                                      ? kPink.withOpacity(0.1)
                                                      : Colors.grey[200],
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  border: Border.all(
                                                    color: canIncrease
                                                        ? kPink
                                                        : Colors.grey[400]!,
                                                    width: 1,
                                                  ),
                                                ),
                                                child: Icon(
                                                  Icons.add,
                                                  size: 18,
                                                  color: canIncrease
                                                      ? kPink
                                                      : Colors.grey[600],
                                                ),
                                              ),
                                              padding: EdgeInsets.zero,
                                              constraints: const BoxConstraints(
                                                minWidth: 32,
                                                minHeight: 32,
                                              ),
                                              // Disable button if quantity reaches stock limit
                                              onPressed: canIncrease
                                                  ? () {
                                                      cart.increaseQuantity(
                                                        cartItem.id,
                                                        availableStock: currentStock,
                                                      ).then((success) {
                                                        if (!success && context.mounted) {
                                                          ScaffoldMessenger.of(
                                                            context,
                                                          ).showSnackBar(
                                                            SnackBar(
                                                              content: Text(
                                                                'Only $currentStock items available in stock',
                                                              ),
                                                              backgroundColor:
                                                                  Colors.orange,
                                                            ),
                                                          );
                                                        }
                                                      });
                                                    }
                                                  : null,
                                            );
                                          },
                                        ),
                                      ],
                                    ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // 5. Total for this item
                      Text(
                                          '₱${(cartItem.price * cartItem.quantity).toStringAsFixed(2)}',
                                          style: TextStyle(
                                            fontWeight: isSelected
                                                ? FontWeight.bold
                                                : FontWeight.normal,
                                            color: isSelected ? kPink : null,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                      // 6. Remove button
                      IconButton(
                                          icon: Icon(
                                            Icons.delete,
                                            color: isSelected
                                                ? Colors.red
                                                : Colors.red.withOpacity(0.7),
                                          ),
                        onPressed: () {
                          // 7. Call the removeItem function
                          cart.removeItem(cartItem.id);
                                            // Clear selection if the removed item was selected
                                            setState(() {
                                              _selectedItemIds.remove(cartItem.id);
                                            });
                        },
                                        ),
                                      ],
                                    ),
                                  ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),

              // 3. --- THIS IS THE NEW PRICE BREAKDOWN CARD (Module 15) ---
          Card(
            margin: const EdgeInsets.all(16),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                    // 4. Use a Column for multiple rows
                children: [
                      // 5. ROW 1: Subtotal
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                          const Text(
                            'Subtotal:',
                            style: TextStyle(fontSize: 16),
                          ),
                          Text(
                            _selectedItemIds.isNotEmpty
                                ? '₱${selectedSubtotal.toStringAsFixed(2)}'
                                : '₱0.00',
                            style: TextStyle(
                              fontSize: 16,
                              color: _selectedItemIds.isNotEmpty
                                  ? null
                                  : Colors.grey[400],
                            ),
                          ),
                    ],
                  ),

                  const SizedBox(height: 8),

                      // 6. ROW 2: VAT
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                          const Text(
                            'VAT (12%):',
                            style: TextStyle(fontSize: 16),
                          ),
                          Text(
                            _selectedItemIds.isNotEmpty
                                ? '₱${selectedVat.toStringAsFixed(2)}'
                                : '₱0.00',
                            style: TextStyle(
                              fontSize: 16,
                              color: _selectedItemIds.isNotEmpty
                                  ? null
                                  : Colors.grey[400],
                            ),
                          ),
                    ],
                  ),

                  const Divider(height: 20, thickness: 1),

                      // 7. ROW 3: Total
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                          const Text(
                            'Total:',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                      Text(
                            _selectedItemIds.isNotEmpty
                                ? '₱${selectedTotal.toStringAsFixed(2)}'
                                : '₱0.00',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: _selectedItemIds.isNotEmpty
                                  ? kPink
                                  : Colors.grey[400],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              // --- END OF NEW CARD ---

              // 6. --- THIS IS THE MODIFIED BUTTON (Module 16) ---
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
              ),
                  // 7. Disable if cart is empty OR no items are selected
                  onPressed: (cart.items.isEmpty || _selectedItemIds.isEmpty)
                      ? null
                      : () {
                // 8. Navigate to our new PaymentScreen
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => PaymentScreen(
                                // 9. Pass the selected total
                                totalAmount: selectedTotal,
                                // Pass selected item IDs (convert Set to List)
                                selectedItemIds: _selectedItemIds.toList(),
                    ),
                  ),
                );
              },
              // 10. No more spinner!
                  child: Text(
                    _selectedItemIds.isNotEmpty
                        ? 'Proceed to Payment${_selectedItemIds.length > 1 ? ' (${_selectedItemIds.length} items)' : ''}'
                        : 'Select items to proceed',
                  ),
                ),
            ),
            ],
          ),
        ],
      ),
    );
  }
}
