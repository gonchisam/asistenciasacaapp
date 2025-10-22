import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'provider/auth_provider.dart';
import 'services/api_service.dart';
import 'services/storage_service.dart';

import 'screens/splash_screen.dart';
import 'screens/login_screen.dart';
import 'screens/home_screen.dart';

void main() {
  // Instanciamos nuestros servicios
  final storageService = StorageService();
  final apiService = ApiService();

  runApp(
    // 1. Declaramos los Providers aquí, en el punto más alto
    MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (context) => AuthProvider(apiService, storageService),
        ),
        // Si quisieras proveer el ApiService directamente (opcional):
        // Provider(create: (context) => apiService),
      ],
      child: const MyApp(), // 2. 'MyApp' ahora es un 'child'
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Asistencia App',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.blue,
        visualDensity: VisualDensity.adaptivePlatformDensity,
      ),
      // 3. ¡LA CORRECCIÓN CLAVE!
      // Usamos un Widget 'AuthGate' que se sienta DEBAJO de los provider
      // y es el único responsable de decidir qué pantalla mostrar.
      home: const AuthGate(),
      // 4. Definimos las rutas (aunque 'AuthGate' manejará la lógica principal)
      routes: {
        '/login': (context) => const LoginScreen(),
        '/home': (context) => const HomeScreen(),
      },
    );
  }
}

/// Este nuevo Widget 'AuthGate' se sienta DEBAJO de los provider
/// y ahora SÍ tiene acceso al 'context' correcto.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    // 5. Escuchamos al AuthProvider
    final auth = Provider.of<AuthProvider>(context);

    // Decidimos qué pantalla mostrar
    switch (auth.status) {
      case AuthStatus.uninitialized:
      case AuthStatus.loading:
      // Muestra Carga...
        return const SplashScreen();
      case AuthStatus.authenticated:
      // Logueado -> Muestra Home
      // Usar 'HomeScreen' directamente aquí SÍ funciona
      // porque 'AuthGate' está *dentro* del árbol de MultiProvider.
        return const HomeScreen();
      case AuthStatus.unauthenticated:
      default:
      // No logueado -> Muestra Login
        return const LoginScreen();
    }
  }
}
