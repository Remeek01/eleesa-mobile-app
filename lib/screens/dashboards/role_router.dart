cd C:\dev\eleesa_system\eleesa_app
Set-Content -Path "lib\screens\dashboards\role_router.dart" -Value (Get-Clipboard -Raw) -Encoding UTF8
git add .
git commit -m "Wire userRole, userName, and userEmail to AnnouncementsScreen"
git push origin main
