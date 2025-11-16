import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:ecommerce_app/widgets/order_card.dart'; // 1. Import our new card

class OrderHistoryScreen extends StatelessWidget {
  const OrderHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // 2. Get the current user
    final User? user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('My Orders'),
      ),
      // 3. Check if the user is logged in
      body: Stack(
        children: [
          // Content layer
          user == null
          ? const Center(
        child: Text('Please log in to see your orders.'),
      )
      // 4. If logged in, show the StreamBuilder
          : StreamBuilder<QuerySnapshot>(

        // 5. --- THIS IS THE CRITICAL NEW QUERY ---
        stream: FirebaseFirestore.instance
            .collection('orders')
        // 6. Filter the 'orders' collection
            .where('userId', isEqualTo: user.uid)
            // 7. Sort by date, newest first
            .orderBy('createdAt', descending: true)
            .snapshots(),

        builder: (context, snapshot) {
          // 8. Handle loading state
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          // 9. Handle error state
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.error_outline, size: 64, color: Colors.red[400]),
                    const SizedBox(height: 16),
                    Text(
                      'Error Loading Orders',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.red[700],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${snapshot.error}',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey[700]),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                      onPressed: () {
                        // Force rebuild
                        Navigator.of(context).pushReplacement(
                          MaterialPageRoute(
                            builder: (context) => const OrderHistoryScreen(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            );
          }

          // 10. Handle no data (no orders)
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.shopping_bag_outlined, size: 64, color: Colors.grey),
                    SizedBox(height: 16),
                    Text(
                      'You have not placed any orders yet.',
                      style: TextStyle(
                        fontSize: 18,
                        color: Colors.grey,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          // 11. We have data! Get the list of order documents
          final orderDocs = snapshot.data!.docs;

          // 12. We have data! Get the list of order documents (already sorted by Firestore)

          // 13. Use ListView.builder to show the list
          return ListView.builder(
            itemCount: orderDocs.length,
            itemBuilder: (context, index) {
              // 14. Get the data for a single order
              final orderData = orderDocs[index].data() as Map<String, dynamic>;

              // 15. Return our custom OrderCard widget
              return OrderCard(orderData: orderData);
            },
          );
        },
      ),
        ],
      ),
    );
  }
}