import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'package:ecommerce_app/screens/auth_wrapper.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:ecommerce_app/providers/cart_provider.dart'; // 1. ADD THIS
import 'package:provider/provider.dart'; // 2. ADD THIS
import 'package:google_fonts/google_fonts.dart'; // 1. ADD THIS IMPORT

// 2. --- SIMPLIFIED PINK COLOR PALETTE ---
// Pink-themed color scheme
const Color kRichBlack = Color(0xFF1D1F24);      // Dark text (excellent contrast)
const Color kPink = Color(0xFFE91E63);           // Primary pink (main brand color)
const Color kLightPink = Color(0xFFF8BBD0);      // Light pink accent
const Color kPinkBackground = Color(0xFFFCE4EC); // Pink background
const Color kPinkCard = Color(0xFFF8BBD0);      // Pink for cards/surfaces
const Color kMediumGray = Color(0xFF6B7280);     // Secondary text
// --- END OF COLOR PALETTE ---

void main() async {

  // 1. Preserve the splash screen
  WidgetsBinding widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);

  // 2. Initialize Firebase (from Module 1)
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // 3. --- MODULE 12.5 FIX: Create provider BEFORE runApp ---
  // We manually create the CartProvider instance *before* runApp
  final cartProvider = CartProvider();
  
  // 4. We call our new initialize method *before* runApp
  cartProvider.initializeAuthListener();

  // 5. --- MODULE 12.5 FIX: Use ChangeNotifierProvider.value ---
  // This is the NEW code for runApp
  runApp(
    // 6. We use ChangeNotifierProvider.value
    ChangeNotifierProvider.value(
      value: cartProvider, // 7. We provide the instance we already created
      child: const MyApp(),
    ),
  );

  // 8. Remove the splash screen after 2 seconds
  Future.delayed(const Duration(seconds: 2), () {
    FlutterNativeSplash.remove();
  });
}

class MyApp extends StatelessWidget {
  const MyApp({super.key}); // Added const constructor

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Art & Craft Materials Store',
      // Ensure responsive design for all screen sizes
      builder: (context, child) {
        return MediaQuery(
          // Ensure text scales properly on different screen sizes
          data: MediaQuery.of(context).copyWith(
            textScaler: MediaQuery.of(context).textScaler.clamp(
              minScaleFactor: 0.8,
              maxScaleFactor: 1.2,
            ),
          ),
          child: child!,
        );
      },

      // 1. --- ENHANCED PINK THEME WITH MODERN DESIGN ---
      theme: ThemeData(
        // 2. Simplified Material 3 color scheme - all pink
        colorScheme: ColorScheme(
          brightness: Brightness.light,
          primary: kPink,                    // Main brand pink
          onPrimary: Colors.white,          // White text on pink
          secondary: kLightPink,           // Light pink accent
          onSecondary: kRichBlack,         // Dark text on light pink
          tertiary: kPink,                 // Pink for CTAs/actions
          onTertiary: Colors.white,         // White text on pink
          error: Colors.red,                // Error color
          onError: Colors.white,            // White text on error
          surface: kPinkCard,               // Pink card/surface color
          onSurface: kRichBlack,            // Main text color
          background: kPinkBackground,      // Pink app background
          onBackground: kRichBlack,         // Text on background
          surfaceVariant: kLightPink,       // Light pink surfaces
          onSurfaceVariant: kMediumGray,    // Secondary text
        ),
        useMaterial3: true,

        // 3. Set the background color for all screens to pink
        scaffoldBackgroundColor: kPinkBackground,

        // 4. --- ENHANCED TYPOGRAPHY WITH GOOGLE FONTS ---
        // Using Lato for clean, modern look (great for e-commerce)
        textTheme: GoogleFonts.latoTextTheme(
          Theme.of(context).textTheme.copyWith(
            displayLarge: GoogleFonts.lato(
              color: kRichBlack,
              fontWeight: FontWeight.bold,
        ),
            displayMedium: GoogleFonts.lato(
              color: kRichBlack,
              fontWeight: FontWeight.bold,
            ),
            displaySmall: GoogleFonts.lato(
              color: kRichBlack,
              fontWeight: FontWeight.w600,
            ),
            headlineMedium: GoogleFonts.lato(
              color: kRichBlack,
              fontWeight: FontWeight.w600,
            ),
            titleLarge: GoogleFonts.lato(
              color: kRichBlack,
              fontWeight: FontWeight.w600,
            ),
            bodyLarge: GoogleFonts.lato(color: kRichBlack),
            bodyMedium: GoogleFonts.lato(color: kMediumGray),
          ),
        ),

        // 5. --- ENHANCED BUTTON STYLES ---
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: kPink,          // Brand pink
            foregroundColor: Colors.white,   // White text
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            elevation: 2,                    // Subtle shadow for depth
          ),
        ),

        // Filled button for important actions (CTAs)
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: kPink,          // Pink for CTAs
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),

        // 6. --- ENHANCED TEXT FIELD STYLE ---
        inputDecorationTheme: InputDecorationTheme(
          filled: true,                      // Filled background
          fillColor: kPinkCard,              // Pink fill
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: kPink.withOpacity(0.3)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: kPink.withOpacity(0.3)),
          ),
          labelStyle: TextStyle(color: kMediumGray),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: kPink, width: 2.0),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Colors.red, width: 1.5),
          ),
        ),

        // 7. --- ENHANCED CARD STYLE ---
        cardTheme: CardThemeData(
          elevation: 2,                       // Subtle shadow for depth
          color: kPinkCard,                    // Pink cards on pink background
          shadowColor: Colors.black.withOpacity(0.1),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16), // More rounded for modern look
          ),
          clipBehavior: Clip.antiAlias,         // Ensures images are rounded
          margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        ),

        // 8. --- ENHANCED APPBAR STYLE ---
        appBarTheme: AppBarTheme(
          backgroundColor: kPinkCard,         // Pink AppBar
          foregroundColor: kRichBlack,         // Dark icons and text
          elevation: 1,                       // Subtle shadow
          centerTitle: true,
          shadowColor: Colors.black.withOpacity(0.05),
          titleTextStyle: GoogleFonts.lato(
            color: kRichBlack,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),

        // 9. --- CHIP THEME (for category filters) ---
        chipTheme: ChipThemeData(
          backgroundColor: kPinkCard,        // Pink chips
          selectedColor: kPink,              // Pink when selected
          labelStyle: GoogleFonts.lato(
            color: kRichBlack,
            fontWeight: FontWeight.w500,
          ),
          secondaryLabelStyle: GoogleFonts.lato(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),

        // 10. --- BADGE THEME ---
        badgeTheme: const BadgeThemeData(
          backgroundColor: kPink,             // Pink for notifications
          textColor: Colors.white,
        ),

        // 11. --- FLOATING ACTION BUTTON THEME ---
        floatingActionButtonTheme: FloatingActionButtonThemeData(
          backgroundColor: kPink,
          foregroundColor: Colors.white,
          elevation: 4,
        ),
      ),
      // --- END OF ENHANCED THEME ---

      home: const AuthWrapper(),
    );
  }
}