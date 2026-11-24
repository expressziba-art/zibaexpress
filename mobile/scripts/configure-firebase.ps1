param([Parameter(Mandatory=$true)][string]$GoogleServicesFile)
$ErrorActionPreference='Stop'
$mobileRoot = Split-Path -Parent $PSScriptRoot
$source = Get-Content -LiteralPath $GoogleServicesFile -Raw | ConvertFrom-Json
$client = @($source.client | Where-Object { $_.client_info.android_client_info.package_name -eq 'com.zibaexpress.zibaexpress' })
if ($client.Count -ne 1) { throw 'Select the Firebase Android app with package com.zibaexpress.zibaexpress.' }
$values = @{
 FIREBASE_API_KEY=$client[0].api_key[0].current_key
 FIREBASE_APP_ID=$client[0].client_info.mobilesdk_app_id
 FIREBASE_SENDER_ID=[string]$source.project_info.project_number
 FIREBASE_PROJECT_ID=$source.project_info.project_id
}
foreach ($value in $values.Values) { if (-not $value) { throw 'Firebase configuration is incomplete.' } }
$configPath=Join-Path $mobileRoot 'config/supabase.local.json'
$config=Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json -AsHashtable
foreach ($entry in $values.GetEnumerator()) { $config[$entry.Key]=$entry.Value }
$config | ConvertTo-Json | Set-Content -LiteralPath $configPath -Encoding utf8
# Standard public Android Firebase resources, needed before Dart starts in a closed app.
$resourceDirectory=Join-Path $mobileRoot 'android/app/src/main/res/values'
$xml=[System.Xml.XmlDocument]::new()
$resources=$xml.CreateElement('resources');[void]$xml.AppendChild($resources)
$androidValues=@{ google_app_id=$values.FIREBASE_APP_ID;google_api_key=$values.FIREBASE_API_KEY;gcm_defaultSenderId=$values.FIREBASE_SENDER_ID;project_id=$values.FIREBASE_PROJECT_ID;google_storage_bucket=$source.project_info.storage_bucket }
foreach ($entry in $androidValues.GetEnumerator()) {
 if ($entry.Value) { $element=$xml.CreateElement('string');$element.SetAttribute('name',$entry.Key);$element.SetAttribute('translatable','false');$element.InnerText=[string]$entry.Value;[void]$resources.AppendChild($element) }
}
$xml.Save((Join-Path $resourceDirectory 'firebase.xml'))
Write-Output 'Firebase public app configuration saved. Stop and rebuild the Android app.'
