param([guid]$DraftId = [guid]::Empty, [switch]$ChoicesOnly, [string]$RebasePlan)

$ErrorActionPreference = 'Stop'
$project = 'https://uucneyuspeqpygiucfvr.supabase.co'
$price = '(?:[+-]?\$\s*[+-]?\d+(?:,\d{3})*(?:\.\d+)?(?:\s+(?:dollars?|USD)\b)?|\bUSD\s+[+-]?\d+(?:,\d{3})*(?:\.\d+)?|[+-]?\d+(?:,\d{3})*(?:\.\d+)?\s+(?:dollars?|USD)\b)'
$popupFields = @(
    'cause_choice_id', 'cause_bill_expense_id', 'delay_in_days', 'visible', 'description',
    'missed_work_days', 'weekly_pay_effect', 'weekly_pay_change', 'balance_change'
)
$categoryPatterns = @{
    'general-cpi-SEHA' = '\b(monthly rent|rent payment)\b'
    'general-cpi-SEHF01' = '\b(electricity bill|electric bill)\b'
    'general-cpi-SEHG' = '\b(water bill|sewer bill|trash bill)\b'
    'general-cpi-SEED' = '\b(phone bill|telephone bill)\b'
    'general-cpi-SAF11' = '\b(groceries|grocery bill)\b'
    'general-cpi-SEFV' = '\b(restaurant bill|restaurant meal|takeout)\b'
    'general-cpi-SAM' = '\b(medical bill|dental bill|clinic bill)\b'
    'general-cpi-SEEB' = '\btuition\b'
}

function Invoke-CmsRpc($Name, $Body = @{}) {
    $json = ConvertTo-Json -InputObject $Body -Depth 12 -Compress
    Invoke-RestMethod -Method Post -Uri "$project/rest/v1/rpc/$Name" -Headers $staffHeaders -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($json))
}

function Read-PopupNumericalField($Version, $PopupId) {
    try {
        Invoke-CmsRpc 'cms_numerical_field_details' @{
            p_version = $Version; p_row = $PopupId
            p_table = 'popup_events'; p_column = 'balance_change'
        }
    } catch {
        if ($_.ErrorDetails.Message -match '"message"\s*:\s*"Unsupported numerical field"') {
            throw 'Hosted Supabase does not support popup CPI yet. Install migration 20261207200420_popup_balance_numerical_connections.sql, then rerun this script.'
        }
        throw
    }
}

function Get-ProposedDescription([string]$Description) {
    $noun = '(?:(?:late|service|repair|replacement|medical|dental|water|phone|grocery|restaurant)\s+)?(?:fee|charge|cost|refund|payment|credit|bill|deduction|penalty|deposit)\b'
    $copy = $Description -replace "(\b(?:a|the|your)\s+)$price\s+($noun)", '$1$2'
    $verb = '(?:paid|pay|charged|charge|cost|costs|spent|spend|received|deducted|credited|refunded)'
    $copy -replace "(\b$verb\s+)$price(?=$|[.!?;]|,\s|\s+(?:for|in|to)\b)", '$1an amount'
}

$config = @{}
Get-Content -LiteralPath (Join-Path $PSScriptRoot '../frontend/.env.local') | ForEach-Object {
    if ($_ -match '^(VITE_SUPABASE_URL|VITE_SUPABASE_PUBLISHABLE_KEY)=(.*)$') {
        $config[$Matches[1]] = $Matches[2].Trim().Trim('"').Trim("'")
    }
}
if (([string]$config.VITE_SUPABASE_URL).TrimEnd('/') -cne $project -or -not $config.VITE_SUPABASE_PUBLISHABLE_KEY) {
    throw 'The frontend configuration does not match the hosted CAC project.'
}

$publicHeaders = @{ apikey = $config.VITE_SUPABASE_PUBLISHABLE_KEY }
$email = Read-Host 'CAC staff email'
$password = Read-Host 'CAC staff password' -AsSecureString
try {
    $credential = [PSCredential]::new($email, $password)
    $loginBody = ConvertTo-Json -Compress -InputObject @{
        email = $email
        password = $credential.GetNetworkCredential().Password
    }
    $login = Invoke-RestMethod -Method Post -Uri "$project/auth/v1/token?grant_type=password" -Headers $publicHeaders -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($loginBody))
} finally {
    $password.Dispose()
    Remove-Variable credential, loginBody -ErrorAction SilentlyContinue
}

$staffHeaders = @{ apikey = $publicHeaders.apikey; Authorization = "Bearer $($login.access_token)" }
$version = $null
try {
    if ((Invoke-CmsRpc 'is_cac_staff') -ne $true) { throw 'CAC staff authorization failed.' }
    $current = @(Invoke-RestMethod -Uri "$project/rest/v1/content_versions?select=version_id,version_number&status=eq.published&order=version_number.desc&limit=1" -Headers $publicHeaders)
    if ($current.Count -ne 1 -or -not $current[0].version_id) { throw 'Could not verify the current published edition.' }

    $carriedPopups = @{}
    if ($RebasePlan) {
        if ($ChoicesOnly) { throw '-RebasePlan includes popup edits. Run without -ChoicesOnly.' }
        $carry = Get-Content -Raw -Encoding UTF8 -LiteralPath $RebasePlan | ConvertFrom-Json
        if ($carry.target_edition -ne $current[0].version_id) {
            throw 'The published edition advanced again. This transfer plan needs to be refreshed.'
        }
        foreach ($popup in $carry.popups) { $carriedPopups.Add($popup.popup_event_id, $popup) }
    }

    if ($DraftId -eq [guid]::Empty) {
        # The installed CPI read model validates the destination before checking the row.
        if (-not $ChoicesOnly) {
            $null = Read-PopupNumericalField $current[0].version_id ([guid]::Empty.ToString())
        }

        $draftName = "Popup wording and CPI $(Get-Date -Format 'yyyy-MM-dd HH-mm-ss')"
        if ($RebasePlan) { $draftName = "Popup wording and CPI - edition $($current[0].version_number) $(Get-Date -Format 'yyyy-MM-dd HH-mm-ss')" }
        $version = Invoke-CmsRpc 'cms_create_draft' @{
            p_source = $current[0].version_id; p_name = $draftName; p_request = [guid]::NewGuid().ToString()
        }
    } else {
        $version = $DraftId.ToString()
    }
    $draft = Invoke-CmsRpc 'cms_read_draft' @{ p_version = $version }
    if ($draft.edition.status -ne 'draft') { throw 'Select an unpublished CMS draft.' }
    if ($draft.workspace.source_version -ne $current[0].version_id) {
        throw "This draft is based on an older edition. The current published edition is $($current[0].version_number)."
    }
    foreach ($eventId in $carriedPopups.Keys) {
        if ($eventId -notin $draft.popup_events.popup_event_id) { throw "Popup $eventId is missing from the new draft." }
    }
    Write-Host "Unpublished draft: $($draft.workspace.name) ($version)"

    $choicePreview = Invoke-CmsRpc 'cms_backfill_choice_cpi' @{
        p_version = $version; p_revision = $draft.workspace.revision; p_apply = $false
    }
    $choiceChanges = @($choicePreview.fields | Where-Object { $_.action -eq 'Connect' })
    $unavailable = @($choicePreview.fields | Where-Object { $_.action -eq 'Calculation unavailable' })
    if ($unavailable.Count -gt 0) { throw "$($unavailable.Count) priced scenario choice fields cannot be connected." }
    Write-Host "Scenario choice fields: $(@($choicePreview.fields).Count) priced, $($choiceChanges.Count) to connect."
    foreach ($group in ($choiceChanges | Group-Object calculation)) {
        Write-Host "  $($group.Name): $($group.Count)"
    }

    $plans = @(
        foreach ($popup in $draft.popup_events) {
            if ($ChoicesOnly -or $null -eq $popup) { continue }
            $field = Read-PopupNumericalField $version $popup.popup_event_id
            if (-not $field.exists -or @($field.calculations | Where-Object { $_.key -eq 'general-cpi' }).Count -ne 1) {
                throw "The CPI menu is unavailable for popup $($popup.popup_event_id)."
            }
            $calculation = 'general-cpi'
            if ($field.connected.key -match '^general-cpi(?:-|$)') {
                $calculation = $field.connected.key
            } elseif ([decimal]$popup.balance_change -lt 0) {
                $categories = @($categoryPatterns.Keys | Where-Object { $popup.description -match $categoryPatterns[$_] })
                if ($categories.Count -eq 1) { $calculation = $categories[0] }
            }
            $description = $popup.description
            $carried = $carriedPopups[$popup.popup_event_id]
            if ($carried.calculation) {
                if ($carried.calculation -notin $field.calculations.key) { throw "The saved CPI selection for popup $($popup.popup_event_id) is unavailable." }
                $calculation = $carried.calculation
            }
            if ($carried.copy_description) {
                if ($description -cne $carried.expected_description -and $description -cne $carried.proposed_description) {
                    throw "The wording for popup $($popup.popup_event_id) has changed since the transfer was prepared."
                }
                $description = $carried.proposed_description
                Write-Host "Popup $($popup.popup_event_id) | $calculation"
                Write-Host "Current: $($popup.description)"
                Write-Host "Carry forward: $description"
            } elseif ($description -match $price) {
                $description = Get-ProposedDescription $description
                Write-Host ""
                Write-Host "Popup $($popup.popup_event_id) | $calculation"
                Write-Host "Original: $($popup.description)"
                Write-Host "Proposed: $description"
                do {
                    $replacement = Read-Host 'Enter replacement wording, or press Enter to keep the proposal if price-free'
                    if (-not [string]::IsNullOrWhiteSpace($replacement)) { $description = $replacement }
                    if ($description -match $price) { Write-Host 'The description still contains a price. Enter the revised wording.' }
                } while ($description -match $price)
            } else {
                Write-Host "Popup $($popup.popup_event_id) | $calculation"
            }
            [pscustomobject]@{
                Popup = $popup; Description = $description; Calculation = $calculation
                Connect = $field.status -ne 'confirmed' -or $field.overridden -or $field.connected.key -ne $calculation
            }
        }
    )
    if ($plans.Count -eq 0 -and $choiceChanges.Count -eq 0) {
        Write-Host 'The scenario choice fields already have CPI connections. No popup changes were requested or found.'
        return
    }
    if ((Read-Host 'Type SAVE to update this draft') -cne 'SAVE') {
        Write-Host "Draft kept without these changes. To resume, run with -DraftId $version."
        return
    }
    $latest = @(Invoke-RestMethod -Uri "$project/rest/v1/content_versions?select=version_id&status=eq.published&order=version_number.desc&limit=1" -Headers $publicHeaders)
    if ($latest.Count -ne 1 -or $latest[0].version_id -ne $draft.workspace.source_version) {
        throw 'The published edition changed while you reviewed the draft.'
    }

    $choiceResult = Invoke-CmsRpc 'cms_backfill_choice_cpi' @{
        p_version = $version; p_revision = $draft.workspace.revision; p_apply = $true
    }
    $revision = $choiceResult.revision
    foreach ($plan in $plans) {
        $popup = $plan.Popup
        if ($popup.description -cne $plan.Description) {
            $fields = @{}
            foreach ($name in $popupFields) { $fields[$name] = $popup.$name }
            $fields.description = $plan.Description
            $saved = Invoke-CmsRpc 'cms_write_popup_event' @{
                p_version = $version; p_revision = $revision
                p_request = [guid]::NewGuid().ToString(); p_event = $popup.popup_event_id; p_fields = $fields
            }
            $revision = $saved.revision
        }
        if ($plan.Connect) {
            $revision = Invoke-CmsRpc 'cms_set_numerical_connection' @{
                p_version = $version; p_revision = $revision; p_table = 'popup_events'
                p_row = $popup.popup_event_id; p_column = 'balance_change'
                p_action = 'confirm'; p_calculation = $plan.Calculation
            }
        }
    }

    $verified = Invoke-CmsRpc 'cms_read_draft' @{ p_version = $version }
    $choiceVerification = Invoke-CmsRpc 'cms_backfill_choice_cpi' @{
        p_version = $version; p_revision = $verified.workspace.revision; p_apply = $false
    }
    if (@($choiceVerification.fields | Where-Object { $_.action -ne 'Already connected' }).Count -gt 0) {
        throw 'Some scenario choice fields still need a CPI connection.'
    }
    if ($plans.Count -gt 0) { $overview = Invoke-CmsRpc 'cms_numerical_overview' @{ p_version = $version } }
    foreach ($plan in $plans) {
        $eventId = $plan.Popup.popup_event_id
        $popup = $verified.popup_events | Where-Object { $_.popup_event_id -eq $eventId }
        foreach ($name in $popupFields) {
            $expected = $plan.Popup.$name
            if ($name -eq 'description') { $expected = $plan.Description }
            if ($popup.$name -cne $expected) { throw "Unexpected saved $name for popup $eventId." }
        }
        $entry = $overview | Where-Object { $_.kind -eq 'popup_events' -and $_.id -eq $eventId }
        $field = $entry.fields | Where-Object { $_.column -eq 'balance_change' }
        if ($field.status -ne 'confirmed' -or $field.overridden -or $field.needs_review) {
            throw "Could not verify the saved CPI connection for popup $eventId."
        }
    }
    if ($verified.edition.status -ne 'draft') { throw 'Could not confirm the edition is still a draft.' }
    Write-Host "Verified $(@($choiceVerification.fields).Count) priced scenario choice fields and $($plans.Count) popup events in unpublished draft '$($verified.workspace.name)' ($version)."
    $preflight = Invoke-CmsRpc 'cms_publication_preflight' @{ p_version = $version }
    if ($preflight.can_publish) {
        Write-Host 'Publication check passed. Open this draft in the CMS and press Publish.'
    } else {
        Write-Host 'The draft was saved. Open it in the CMS to review the publication findings before publishing.'
        $preflight.findings | ForEach-Object { Write-Host "  $($_.code) $($_.message)" }
    }
} catch {
    if ($version) { Write-Host "Draft $version can be reopened or resumed with -DraftId $version." }
    throw
} finally {
    Remove-Variable staffHeaders, login -ErrorAction SilentlyContinue
}
