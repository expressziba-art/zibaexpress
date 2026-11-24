# Run the customer app in VS Code

1. Open this `mobile` folder in VS Code.
2. Run **Developer: Reload Window** from the command palette (`Ctrl+Shift+P`) after the initial SDK configuration.
3. Open **Run and Debug** (`Ctrl+Shift+D`).
4. Choose **ZibaExpress Customer Preview (Chrome)**.
5. Press **F5**. Chrome opens the customer app at `http://localhost:3002`.

This preview uses `lib/demo.dart`, so no backend credentials are required. The production entry point `lib/main.dart` requires Supabase configuration. The existing Codex preview uses port 3001; VS Code uses 3002 so the two can run together.

The Flutter/Dart extensions are already installed on this machine. The local workspace settings point to the Flutter SDK downloaded for this project and its package cache. If you move the project to another computer, update **Dart: Flutter SDK Path** to that machine's SDK and remove the machine-specific environment paths in `.vscode/settings.json`.

If Chrome cannot launch, select **ZibaExpress Customer Preview (Web Server)** instead, press F5, then open `http://127.0.0.1:3002` yourself. Stop an existing VS Code debug session before starting another on that port.

Edit `lib/features/storefront.dart` for the storefront, `lib/core/brand.dart` for brand styling, and `lib/core/strings.dart` for translations. Save changes while debugging to hot reload; use Flutter Hot Restart for initialization changes.
