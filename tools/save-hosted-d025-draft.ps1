$ErrorActionPreference = 'Stop'
$project = 'https://uucneyuspeqpygiucfvr.supabase.co'
$draftName = 'D025 childcare popup test'
$title = 'Childcare falls through'
$callout = 'Call out of work for two days to watch Maya yourself'
$prompt = 'The family friend who usually picks Maya up from her childcare center and watches her while you work is sick and cannot help for the next two days. Because the center closes before your shift ends, your quick solution is to book a last-minute babysitter through an on-demand care app who can drive to pick Maya up and watch her at home.'
$generalFact = 'A Census Bureau study of U.S. households found that problems finding adequate childcare were accompanied by time away from work.'
$paidChoices = @{
    'Arrange three hours of after-school care on each of the two days' = @{
        amount = -129.96
        response = 'You covered both afternoons in full for $129.96. Your work schedule stayed intact without asking for any favors from your manager, at a heavy cost to your balance.'
    }
    'Arrange 90 minutes of care each day and agree on earlier shifts with your employer' = @{
        amount = -64.98
        response = 'You cut the care bill to $64.98 and worked adjusted hours to make pickup on time. You saved $64.98, though you are nervous about future schedule flexibility at work after using this favor.'
    }
}
$calloutResponse = 'You avoided paying a last-minute sitter today, but missing two shifts lowers your upcoming paycheck and puts your standing at work at risk.'

function Invoke-CmsRpc($Name, $Body = @{}) {
    Invoke-RestMethod -Method Post -Uri "$project/rest/v1/rpc/$Name" `
        -Headers $staffHeaders -ContentType 'application/json; charset=utf-8' `
        -Body ([Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -InputObject $Body -Depth 12 -Compress)))
}

function Get-CurrentEdition($Headers) {
    $editions = Invoke-RestMethod -Uri "$project/rest/v1/content_versions?select=version_id,version_number&status=eq.published&order=version_number.desc&limit=1" -Headers $Headers
    if ($editions.Count -ne 1) { throw 'Could not verify the current published edition.' }
    $editions[0]
}

$config = @{}
Get-Content -LiteralPath (Join-Path $PSScriptRoot '../frontend/.env.local') | ForEach-Object {
    if ($_ -match '^(VITE_SUPABASE_URL|VITE_SUPABASE_PUBLISHABLE_KEY)=(.*)$') {
        $config[$Matches[1]] = $Matches[2].Trim()
    }
}
if ($config.VITE_SUPABASE_URL -cne $project -or -not $config.VITE_SUPABASE_PUBLISHABLE_KEY) {
    throw 'The frontend configuration does not match the expected hosted CAC project.'
}
$publicHeaders = @{ apikey = $config.VITE_SUPABASE_PUBLISHABLE_KEY }
Write-Host "Hosted CAC project verified: $project"
$email = Read-Host 'CAC staff email'
$password = Read-Host 'CAC staff password' -AsSecureString
try {
    $credentials = [PSCredential]::new($email, $password)
    $login = Invoke-RestMethod -Method Post -Uri "$project/auth/v1/token?grant_type=password" `
        -Headers $publicHeaders -ContentType 'application/json; charset=utf-8' `
        -Body ([Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -Compress -InputObject @{
            email = $email
            password = $credentials.GetNetworkCredential().Password
        })))
} finally {
    $password.Dispose()
    Remove-Variable credentials -ErrorAction SilentlyContinue
}

$staffHeaders = @{ apikey = $publicHeaders.apikey; Authorization = "Bearer $($login.access_token)" }
try {
    if ((Invoke-CmsRpc 'is_cac_staff') -ne $true) { throw 'CAC staff authorization failed.' }
    $current = Get-CurrentEdition $publicHeaders
    $allDrafts = Invoke-CmsRpc 'cms_list_drafts'
    $matches = @($allDrafts | Where-Object { $_.name -ceq $draftName })
    if ($matches.Count -gt 1 -or ($matches.Count -eq 1 -and $matches[0].source_version -ne $current.version_id)) {
        throw 'The named D025 draft is ambiguous or based on an older edition. Review it in the CMS.'
    }
    $version = if ($matches.Count -eq 1) {
        $matches[0].version_id
    } else {
        Invoke-CmsRpc 'cms_create_draft' @{
            p_source = $current.version_id
            p_name = $draftName
            p_request = [guid]::NewGuid().ToString()
        }
    }

    $draft = Invoke-CmsRpc 'cms_read_draft' @{ p_version = $version }
    $scenarios = @($draft.scenarios | Where-Object { $_.title -ceq $title })
    if ($scenarios.Count -ne 1) { throw 'Expected exactly one D025 scenario.' }
    $scenario = $scenarios[0]
    $scenarioId = $scenario.scenario_id
    $choices = @($draft.choices | Where-Object { $_.scenario_id -eq $scenarioId })
    $facts = @($draft.facts | Where-Object { $_.scenario_id -eq $scenarioId })
    $paid = @($choices | Where-Object { $paidChoices.ContainsKey($_.choice_text) })
    if ($paid.Count -ne 2 -or @($paid.choice_text | Sort-Object -Unique).Count -ne 2) {
        throw 'Expected both D025 paid-care choices.'
    }
    foreach ($choice in $paid) {
        if ([decimal]$choice.balance_change -ne [decimal]$paidChoices[$choice.choice_text].amount) {
            throw 'A paid-care amount differs from the reviewed D025 content. Review the draft before editing.'
        }
    }
    if (@($facts | Where-Object { $_.fact_role -eq 'general' }).Count -ne 1) {
        throw 'The original D025 general fact and its provenance are required.'
    }

    if ($draft.workspace.revision -eq 0) {
        if ($choices.Count -ne 2) { throw 'The source already has additional D025 choices.' }
        $choicePayload = @(
            foreach ($choice in $choices) {
                @{
                    choice_id = $choice.choice_id
                    choice_text = $choice.choice_text
                    response_text = $paidChoices[$choice.choice_text].response
                    balance_change = $choice.balance_change
                    upfront_cost = $choice.upfront_cost
                    requires_cac = $choice.requires_cac
                    next_scenario_id = $choice.next_scenario_id
                }
            }
            @{
                choice_id = $null; choice_text = $callout; response_text = $calloutResponse
                balance_change = 0; upfront_cost = 0; requires_cac = $false; next_scenario_id = $null
            }
        )
        $factPayload = @(
            foreach ($fact in $facts) {
                @{
                    original_role = $fact.fact_role
                    fact_role = $fact.fact_role
                    display_text = if ($fact.fact_role -eq 'general') { $generalFact } else { $fact.display_text }
                    source_url = $fact.source_url
                    reporting_period = $fact.reporting_period
                    copy_kind = $fact.copy_kind
                    verified = $fact.verified
                }
            }
        )
        $null = Invoke-CmsRpc 'cms_save_scenario_content' @{
            p_version = $version; p_revision = 0; p_request = [guid]::NewGuid().ToString()
            p_scenario = $scenarioId; p_title = $title; p_description = $prompt
            p_category = $scenario.category_id; p_persona = $scenario.persona_intent
            p_schedule = $scenario.schedule_type; p_day = $scenario.default_day
            p_choices = $choicePayload; p_facts = $factPayload
        }
        $draft = Invoke-CmsRpc 'cms_read_draft' @{ p_version = $version }
    }

    $savedScenario = $draft.scenarios | Where-Object { $_.scenario_id -eq $scenarioId }
    $savedChoices = @($draft.choices | Where-Object { $_.scenario_id -eq $scenarioId })
    $newChoice = @($savedChoices | Where-Object { $_.choice_text -ceq $callout })
    $savedFact = $draft.facts | Where-Object { $_.scenario_id -eq $scenarioId -and $_.fact_role -eq 'general' }
    if ($draft.workspace.revision -notin 1, 2 -or $savedScenario.description -cne $prompt -or
        $savedChoices.Count -ne 3 -or $newChoice.Count -ne 1 -or $newChoice[0].response_text -cne $calloutResponse -or
        $newChoice[0].balance_change -ne 0 -or $newChoice[0].upfront_cost -ne 0 -or
        $newChoice[0].requires_cac -or $savedFact.display_text -cne $generalFact) {
        throw 'The current draft does not match the expected D025 update. Review it in the CMS.'
    }
    foreach ($choice in ($savedChoices | Where-Object { $paidChoices.ContainsKey($_.choice_text) })) {
        if ($choice.response_text -cne $paidChoices[$choice.choice_text].response) {
            throw 'A saved paid-care response does not match the requested D025 edit.'
        }
    }
    $choiceId = $newChoice[0].choice_id
    if ($draft.workspace.revision -eq 1) {
        $null = Invoke-CmsRpc 'cms_write_popup_event' @{
            p_version = $version; p_revision = 1; p_request = [guid]::NewGuid().ToString(); p_event = $null
            p_fields = @{
                cause_choice_id = $choiceId; cause_bill_expense_id = $null; delay_in_days = 1
                visible = $false; description = $null; missed_work_days = 2
                weekly_pay_effect = 'unchanged'; weekly_pay_change = 0; balance_change = 0
            }
        }
        $draft = Invoke-CmsRpc 'cms_read_draft' @{ p_version = $version }
    }
    $popups = @($draft.popup_events | Where-Object { $_.cause_choice_id -eq $choiceId })
    if ($draft.edition.status -ne 'draft' -or $draft.workspace.revision -ne 2 -or $popups.Count -ne 1 -or
        $popups[0].visible -ne $false -or $popups[0].delay_in_days -ne 1 -or $popups[0].missed_work_days -ne 2 -or
        $popups[0].weekly_pay_effect -ne 'unchanged' -or $popups[0].balance_change -ne 0) {
        throw 'The hosted draft or its popup could not be verified.'
    }
    Write-Host "Verified unpublished D025 draft '$draftName' ($version), revision 2, from edition $($current.version_number)."
} finally {
    Remove-Variable staffHeaders, login -ErrorAction SilentlyContinue
}
