#Requires -RunAsAdministrator

<#
.SYNOPSIS
    Erstellt einen lokalen Admin-Benutzer "LocAdm" mit sicherem Passwort
.DESCRIPTION
    Dieses Skript erstellt einen lokalen Benutzer "LocAdm", fügt ihn zur Administratorengruppe hinzu,
    setzt das Passwort auf "läuft nicht ab" und fordert zur Fingerabdruck-Registrierung auf.
.NOTES
    Author: Niklas
    Erfordert Administratorrechte
#>

# Farbdefinitionen für bessere Lesbarkeit
$ErrorActionPreference = "Stop"

function Write-ColorOutput {
    param(
        [string]$Message,
        [string]$Color = "White"
    )
    Write-Host $Message -ForegroundColor $Color
}

function Test-PasswordComplexity {
    param(
        [string]$Password
    )
    
    $hasUpperCase = $Password -cmatch '[A-Z]'
    $hasLowerCase = $Password -cmatch '[a-z]'
    $hasNumber = $Password -match '\d'
    $hasSpecialChar = $Password -match '[^a-zA-Z0-9]'
    $isCorrectLength = $Password.Length -ge 12
    
    $result = @{
        IsValid = $hasUpperCase -and $hasLowerCase -and $hasNumber -and $hasSpecialChar -and $isCorrectLength
        HasUpperCase = $hasUpperCase
        HasLowerCase = $hasLowerCase
        HasNumber = $hasNumber
        HasSpecialChar = $hasSpecialChar
        IsCorrectLength = $isCorrectLength
    }
    
    return $result
}

# Banner
Clear-Host
Write-ColorOutput "`n========================================" "Cyan"
Write-ColorOutput "   Lokaler Admin-Benutzer Ersteller" "Cyan"
Write-ColorOutput "========================================`n" "Cyan"

# Benutzername definieren
$Username = "LocAdm"

# Prüfen ob Benutzer bereits existiert
try {
    $existingUser = Get-LocalUser -Name $Username -ErrorAction SilentlyContinue
    if ($existingUser) {
        Write-ColorOutput "WARNUNG: Benutzer '$Username' existiert bereits!" "Yellow"
        $overwrite = Read-Host "Möchten Sie den Benutzer löschen und neu erstellen? (J/N)"
        if ($overwrite -eq 'J' -or $overwrite -eq 'j') {
            Remove-LocalUser -Name $Username -Confirm:$false
            Write-ColorOutput "Benutzer '$Username' wurde gelöscht.`n" "Green"
        } else {
            Write-ColorOutput "Vorgang abgebrochen." "Red"
            exit
        }
    }
} catch {
    # Benutzer existiert nicht, fortfahren
}

# Passwort-Eingabe mit Validierung
Write-ColorOutput "Passwortanforderungen:" "Yellow"
Write-ColorOutput "  - Mindestens 12 Zeichen lang" "White"
Write-ColorOutput "  - Mindestens 1 Großbuchstabe (A-Z)" "White"
Write-ColorOutput "  - Mindestens 1 Kleinbuchstabe (a-z)" "White"
Write-ColorOutput "  - Mindestens 1 Ziffer (0-9)" "White"
Write-ColorOutput "  - Mindestens 1 Sonderzeichen (!@#$%^&* etc.)`n" "White"

$passwordValid = $false
$attempts = 0
$maxAttempts = 3

while (-not $passwordValid -and $attempts -lt $maxAttempts) {
    $attempts++
    
    $SecurePassword = Read-Host "Geben Sie das gewünschte Passwort ein" -AsSecureString
    $SecurePasswordConfirm = Read-Host "Bestätigen Sie das Passwort" -AsSecureString
    
    # Passwörter in Klartext konvertieren für Vergleich und Validierung
    $BSTR = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($SecurePassword)
    $PlainPassword = [System.Runtime.InteropServices.Marshal]::PtrToStringAuto($BSTR)
    
    $BSTR2 = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($SecurePasswordConfirm)
    $PlainPasswordConfirm = [System.Runtime.InteropServices.Marshal]::PtrToStringAuto($BSTR2)
    
    # Speicher freigeben
    [System.Runtime.InteropServices.Marshal]::ZeroFreeBSTR($BSTR)
    [System.Runtime.InteropServices.Marshal]::ZeroFreeBSTR($BSTR2)
    
    # Passwörter vergleichen
    if ($PlainPassword -ne $PlainPasswordConfirm) {
        Write-ColorOutput "`nFEHLER: Die Passwörter stimmen nicht überein!`n" "Red"
        $PlainPassword = $null
        $PlainPasswordConfirm = $null
        continue
    }
    
    # Passwort-Komplexität prüfen
    $validation = Test-PasswordComplexity -Password $PlainPassword
    
    if ($validation.IsValid) {
        $passwordValid = $true
        Write-ColorOutput "`nPasswort erfüllt alle Anforderungen!`n" "Green"
    } else {
        Write-ColorOutput "`nFEHLER: Passwort erfüllt nicht alle Anforderungen:" "Red"
        if (-not $validation.IsCorrectLength) { Write-ColorOutput "  ✗ Mindestens 12 Zeichen erforderlich" "Red" }
        if (-not $validation.HasUpperCase) { Write-ColorOutput "  ✗ Mindestens 1 Großbuchstabe erforderlich" "Red" }
        if (-not $validation.HasLowerCase) { Write-ColorOutput "  ✗ Mindestens 1 Kleinbuchstabe erforderlich" "Red" }
        if (-not $validation.HasNumber) { Write-ColorOutput "  ✗ Mindestens 1 Ziffer erforderlich" "Red" }
        if (-not $validation.HasSpecialChar) { Write-ColorOutput "  ✗ Mindestens 1 Sonderzeichen erforderlich" "Red" }
        Write-Host ""
    }
    
    # Klartext-Passwörter aus Speicher löschen
    $PlainPassword = $null
    $PlainPasswordConfirm = $null
}

if (-not $passwordValid) {
    Write-ColorOutput "Maximale Anzahl von Versuchen erreicht. Vorgang abgebrochen." "Red"
    exit
}

# Benutzer erstellen
try {
    Write-ColorOutput "Erstelle Benutzer '$Username'..." "Cyan"
    New-LocalUser -Name $Username -Password $SecurePassword -FullName "Lokaler Administrator" -Description "Lokales Admin-Konto für Fingerabdruck-Authentifizierung" -ErrorAction Stop
    Write-ColorOutput "✓ Benutzer '$Username' erfolgreich erstellt" "Green"
    
    # Passwort auf "läuft nicht ab" setzen
    Write-ColorOutput "Setze Passwort auf 'läuft nicht ab'..." "Cyan"
    Set-LocalUser -Name $Username -PasswordNeverExpires $true -ErrorAction Stop
    Write-ColorOutput "✓ Passwort-Ablauf deaktiviert" "Green"
    
    # Benutzer zur Administratorengruppe hinzufügen
    Write-ColorOutput "Füge Benutzer zur Administratorengruppe hinzu..." "Cyan"
    Add-LocalGroupMember -Group "Administratoren" -Member $Username -ErrorAction Stop
    Write-ColorOutput "✓ Benutzer zur Gruppe 'Administratoren' hinzugefügt" "Green"
    
} catch {
    Write-ColorOutput "`nFEHLER beim Erstellen des Benutzers: $($_.Exception.Message)" "Red"
    exit
}

# Abschluss-Informationen
Write-ColorOutput "`n========================================" "Green"
Write-ColorOutput "   Benutzer erfolgreich erstellt!" "Green"
Write-ColorOutput "========================================`n" "Green"

Write-ColorOutput "Benutzername: .\$Username" "White"
Write-ColorOutput "Passwort-Ablauf: Deaktiviert" "White"
Write-ColorOutput "Gruppe: Administratoren`n" "White"

Write-ColorOutput "========================================" "Yellow"
Write-ColorOutput "   NÄCHSTE SCHRITTE" "Yellow"
Write-ColorOutput "========================================`n" "Yellow"

Write-ColorOutput "1. Melden Sie sich JETZT als '.\LocAdm' an:" "Cyan"
Write-ColorOutput "   - Drücken Sie Windows-Taste + L zum Sperren" "White"
Write-ColorOutput "   - Klicken Sie auf 'Anderer Benutzer'" "White"
Write-ColorOutput "   - Geben Sie ein: .\LocAdm" "White"
Write-ColorOutput "   - Geben Sie Ihr Passwort ein`n" "White"

Write-ColorOutput "2. Fingerabdruck registrieren:" "Cyan"
Write-ColorOutput "   - Öffnen Sie: Einstellungen → Konten → Anmeldeoptionen" "White"
Write-ColorOutput "   - Klicken Sie auf 'Fingerabdruckerkennung (Windows Hello)'" "White"
Write-ColorOutput "   - Klicken Sie auf 'Einrichten'" "White"
Write-ColorOutput "   - Registrieren Sie einen ANDEREN Finger als beim Hauptkonto`n" "White"

Write-ColorOutput "WICHTIG:" "Red"
Write-ColorOutput "Verwenden Sie einen ANDEREN Fingerabdruck als bei Ihrem" "Red"
Write-ColorOutput "Hauptbenutzerkonto, um beide Konten unterscheiden zu können!`n" "Red"

Write-ColorOutput "========================================`n" "Green"

# Aufräumen
$SecurePassword = $null
[System.GC]::Collect()

Write-ColorOutput "Drücken Sie eine beliebige Taste zum Beenden..." "Gray"
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
