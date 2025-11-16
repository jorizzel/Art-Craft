import 'dart:async'; // 1. ADD THIS (for StreamSubscription)
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart'; // 2. ADD THIS
import 'package:cloud_firestore/cloud_firestore.dart'; // 3. ADD THIS

// 1. A simple class to hold the data for an item in the cart
class CartItem {
  final String id;       // The unique product ID
  final String name;
  final double price;
  int quantity;        // Quantity can change, so it's not final

  CartItem({
    required this.id,
    required this.name,
    required this.price,
    this.quantity = 1, // Default to 1 when added
  });

  // 1. ADD THIS: A method to convert our CartItem object into a Map
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'price': price,
      'quantity': quantity,
    };
  }

  // 2. ADD THIS: A factory constructor to create a CartItem from a Map
  factory CartItem.fromJson(Map<String, dynamic> json) {
    return CartItem(
      id: json['id'],
      name: json['name'],
      price: json['price'],
      quantity: json['quantity'],
    );
  }
}

// 1. The CartProvider class "mixes in" ChangeNotifier
class CartProvider with ChangeNotifier {

  // 4. Change this: _items is no longer final
  List<CartItem> _items = [];

  // 5. ADD THESE: New properties for auth and database
  String? _userId; // Will hold the current user's ID
  StreamSubscription? _authSubscription; // To listen to auth changes

  // 6. ADD THESE: Get Firebase instances
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // 3. A public "getter" to let widgets *read* the list of items
  List<CartItem> get items => _items;

  // --- THIS IS THE GETTERS SECTION ---

  // 1. RENAME 'totalPrice' to 'subtotal'
  //    This is the total price *before* tax.
  double get subtotal {
    double total = 0.0;
    for (var item in _items) {
      total += (item.price * item.quantity);
    }
    return total;
  }

  // 2. ADD this new getter for VAT (12%)
  double get vat {
    return subtotal * 0.12; // 12% of the subtotal
  }

  // 3. ADD this new getter for the FINAL total
  double get totalPriceWithVat {
    return subtotal + vat;
  }

  // 4. We can leave the old 'totalPrice' getter for now,
  //    or delete it. Let's update 'itemCount' to be cleaner:
  int get itemCount {
    // This 'fold' is a cleaner way to sum a list.
    return _items.fold(0, (total, item) => total + item.quantity);
  }

  // 7. --- MODULE 12.5 FIX: Empty constructor ---
  CartProvider() {
  }

  // 8. --- MODULE 12.5 FIX: Moved auth listener to separate method ---
  // This new PUBLIC method. We moved all the logic here.
  void initializeAuthListener() {
    _authSubscription = _auth.authStateChanges().listen((User? user) {
      if (user == null) {
        // User is logged out
        _userId = null;
        _items = []; // Clear local cart
      } else {
        // User is logged in
        _userId = user.uid;
        _fetchCart(); // Load their cart from Firestore
      }
      // Notify listeners to update UI (e.g., clear cart badge on logout)
      notifyListeners();
    });
  }

  // 9. ADD THIS: Fetches the cart from Firestore
  Future<void> _fetchCart() async {
    if (_userId == null) return; // Not logged in, nothing to fetch

    try {
      // 1. Get the user's specific cart document
      final doc = await _firestore.collection('userCarts').doc(_userId).get();

      if (doc.exists && doc.data()!['cartItems'] != null) {
        // 2. Get the list of items from the document
        final List<dynamic> cartData = doc.data()!['cartItems'];

        // 3. Convert that list of Maps into our List<CartItem>
        //    (This is why we made CartItem.fromJson!)
        _items = cartData.map((item) => CartItem.fromJson(item)).toList();
      } else {
        // 4. The user has no saved cart, start with an empty one
        _items = [];
      }
    } catch (e) {
      print('Error fetching cart: $e');
      _items = []; // On error, default to an empty cart
    }
    notifyListeners(); // Update the UI
  }

  // 10. ADD THIS: Saves the current local cart to Firestore
  Future<void> _saveCart() async {
    if (_userId == null) return; // Not logged in, nowhere to save

    try {
      // 1. Convert our List<CartItem> into a List<Map>
      //    (This is why we made toJson()!)
      final List<Map<String, dynamic>> cartData =
      _items.map((item) => item.toJson()).toList();

      // 2. Find the user's document and set the 'cartItems' field
      await _firestore.collection('userCarts').doc(_userId).set({
        'cartItems': cartData,
      });
    } catch (e) {
      print('Error saving cart: $e');
    }
  }

  // 1. THIS IS THE OLD FUNCTION:
  // void addItem(String id, String name, double price) { ... }

  // 2. THIS IS THE NEW, UPDATED FUNCTION (Module 14: Updated to accept quantity, Module 16: Added stock checking)
  //    Now with stock checking
  Future<bool> addItem(String id, String name, double price, int quantity, {int? availableStock}) async {
    // Check if item is already in cart
    var index = _items.indexWhere((item) => item.id == id);
    int currentCartQuantity = index != -1 ? _items[index].quantity : 0;
    int newTotalQuantity = currentCartQuantity + quantity;
    
    // If stock is provided, check availability
    if (availableStock != null && newTotalQuantity > availableStock) {
      return false; // Cannot add more than available stock
    }

    if (index != -1) {
      // 4. If YES: Add the new quantity to the existing quantity
      _items[index].quantity += quantity;
    } else {
      // 5. If NO: Add the item with the specified quantity
      _items.add(CartItem(
        id: id,
        name: name,
        price: price,
        quantity: quantity, // Use the quantity from the parameter
      ));
    }

    _saveCart(); // This is the same
    notifyListeners(); // Tell widgets to rebuild
    return true; // Successfully added
  }

  // 11. The "Remove Item from Cart" logic
  void removeItem(String id) {
    _items.removeWhere((item) => item.id == id);

    _saveCart(); // 11. ADD THIS LINE
    notifyListeners(); // Tell widgets to rebuild
  }

  // 11.5. ADD THIS: Increase quantity of an item (with stock checking)
  Future<bool> increaseQuantity(String id, {int? availableStock}) async {
    final index = _items.indexWhere((item) => item.id == id);
    if (index != -1) {
      // Check stock if provided
      if (availableStock != null && _items[index].quantity >= availableStock) {
        return false; // Cannot increase beyond available stock
      }
      _items[index].quantity++;
      _saveCart();
      notifyListeners();
      return true;
    }
    return false;
  }

  // 11.6. ADD THIS: Decrease quantity of an item (removes if quantity becomes 0)
  void decreaseQuantity(String id) {
    final index = _items.indexWhere((item) => item.id == id);
    if (index != -1) {
      if (_items[index].quantity > 1) {
        _items[index].quantity--;
        _saveCart();
        notifyListeners();
      } else {
        // If quantity is 1, remove the item instead
        removeItem(id);
      }
    }
  }

  // 1. ADD THIS: Creates an order in the 'orders' collection (Module 10)
  Future<void> placeOrder() async {
    // 2. Check if we have a user and items
    if (_userId == null || _items.isEmpty) {
      // Don't place an order if cart is empty or user is logged out
      throw Exception('Cart is empty or user is not logged in.');
    }

    try {
      // Capture current cart snapshot to use within transaction
      final List<CartItem> itemsToOrder = List<CartItem>.from(_items);

      // 3. Convert our List<CartItem> to a List<Map> using toJson()
      final List<Map<String, dynamic>> cartData =
          itemsToOrder.map((item) => item.toJson()).toList();

      // 1. --- THIS IS THE CHANGE (Module 15) ---
      //    Get all our new calculated values
      final double sub = subtotal;
      final double v = vat;
      final double total = totalPriceWithVat;
      final int count = itemCount;

      await _firestore.runTransaction((transaction) async {
        // 1. Verify and decrement stock for each product
        for (final item in itemsToOrder) {
          final productRef = _firestore.collection('products').doc(item.id);
          final productSnapshot = await transaction.get(productRef);

          if (!productSnapshot.exists) {
            throw Exception('Product "${item.name}" does not exist.');
          }

          final data = productSnapshot.data() as Map<String, dynamic>;
          final int currentStock = (data['stock'] ?? 0) is int
              ? data['stock'] as int
              : int.tryParse(data['stock']?.toString() ?? '0') ?? 0;

          if (currentStock < item.quantity) {
            throw Exception(
              'Not enough stock for "${item.name}". Available: $currentStock, requested: ${item.quantity}.',
            );
          }

          transaction.update(productRef, {
            'stock': currentStock - item.quantity,
          });
        }

        // 2. Save the order inside the same transaction
        final orderRef = _firestore.collection('orders').doc();
        transaction.set(orderRef, {
        'userId': _userId,
          'items': cartData, // Our list of item maps
        'subtotal': sub,       // 3. ADD THIS
        'vat': v,            // 4. ADD THIS
        'totalPrice': total,   // 5. This is now the VAT-inclusive price
        'itemCount': count,
          'status': 'Pending', // 6. IMPORTANT: For admin verification
          'createdAt': FieldValue.serverTimestamp(), // For sorting
        });
      });
      // --- END OF CHANGE ---

      // 7. Note: We DO NOT clear the cart here.
      //    We'll call clearCart() separately from the UI after this succeeds.
      
    } catch (e) {
      print('Error placing order: $e');
      // 8. Re-throw the error so the UI can catch it
      throw e;
    }
  }

  // 8.5. ADD THIS: Places an order for a single selected item
  Future<void> placeOrderForItem(String itemId) async {
    // Check if we have a user and the item exists
    if (_userId == null) {
      throw Exception('User is not logged in.');
    }

    // Find the item in the cart
    final itemIndex = _items.indexWhere((item) => item.id == itemId);
    if (itemIndex == -1) {
      throw Exception('Item not found in cart.');
    }

    final selectedItem = _items[itemIndex];

    try {
      // Convert single item to list
      final List<Map<String, dynamic>> cartData = [selectedItem.toJson()];
      
      // Calculate totals for single item
      final double sub = selectedItem.price * selectedItem.quantity;
      final double v = sub * 0.12;
      final double total = sub + v;
      final int count = selectedItem.quantity;

      await _firestore.runTransaction((transaction) async {
        // Verify and decrement stock for the selected product
        final productRef = _firestore.collection('products').doc(selectedItem.id);
        final productSnapshot = await transaction.get(productRef);

        if (!productSnapshot.exists) {
          throw Exception('Product "${selectedItem.name}" does not exist.');
        }

        final data = productSnapshot.data() as Map<String, dynamic>;
        final int currentStock = (data['stock'] ?? 0) is int
            ? data['stock'] as int
            : int.tryParse(data['stock']?.toString() ?? '0') ?? 0;

        if (currentStock < selectedItem.quantity) {
          throw Exception(
            'Not enough stock for "${selectedItem.name}". Available: $currentStock, requested: ${selectedItem.quantity}.',
          );
        }

        transaction.update(productRef, {
          'stock': currentStock - selectedItem.quantity,
        });

        // Save the order inside the same transaction
        final orderRef = _firestore.collection('orders').doc();
        transaction.set(orderRef, {
          'userId': _userId,
          'items': cartData,
          'subtotal': sub,
          'vat': v,
          'totalPrice': total,
          'itemCount': count,
          'status': 'Pending',
          'createdAt': FieldValue.serverTimestamp(),
        });
      });
      
    } catch (e) {
      print('Error placing order for item: $e');
      throw e; 
    }
  }

  // 9. ADD THIS: Clears the cart locally AND in Firestore
  Future<void> clearCart() async {
    // 10. Clear the local list
    _items = [];

    // 11. If logged in, clear the Firestore cart as well
    if (_userId != null) {
      try {
        // 12. Set the 'cartItems' field in their cart doc to an empty list
        await _firestore.collection('userCarts').doc(_userId).set({
          'cartItems': [],
        });
      } catch (e) {
        print('Error clearing Firestore cart: $e');
      }
    }

    // 13. Notify all listeners (this will clear the UI)
    notifyListeners();
  }

  // 12. ADD THIS METHOD (or update it if it exists)
  @override
  void dispose() {
    _authSubscription?.cancel(); // Cancel the auth listener
    super.dispose();
  }
}