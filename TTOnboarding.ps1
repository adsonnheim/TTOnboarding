#Get all info needed: first name, last name
<#
Info Needed:
    - First Name x
    - Last Name x
    - Location x
    - Title x
    - Shift x
    - Department x
    - Phone Number 
    - Manager 
    - Company 

Info Used:
    - Name = First Name + Last Name
    - SamAccountName = First Name Initial + Last Name
    - GivenName = First Name
    - SurName = Last Name
    - DisplayName = First Name + Last Name
    - Description = Location Title, Shift Shift
    - EmailAddress = First Name + Last Name
    - ChangePasswordAtLogon = N/A
    - Enabled = N/A
    - AccountPassword = N/A
    - Path = Department
    - MobilePhone = Phone Number
#>

$EnvFilePath = "./.env.local"

If (-not (Test-Path $EnvFilePath -PathType Leaf)) {
	Write-Error "Error: .env.local file not found at $($EnvFilePath)"
	Exit 1
}

$Env = @{}
$EnvLines = Get-Content $EnvFilePath

ForEach ($Line in $EnvLines) {
	$TrimmedLine = $Line.Trim()
	
	If ([string]::IsNullOrEmpty($TrimmedLine) -or $TrimmedLine.StartsWith('#')) {
		Continue
	}
	
	$Name, $Value = $TrimmedLine -split '=', 2
	$Env.Add($Name, $Value)
}

Function PrintCurrentUser {
    Param (
        [int]$BeingEdited = -1
    )

    Write-Host "+----------+----------+"
    $I = 0
    $EnvLines = Get-Content $EnvFilePath

    ForEach ($Line in $EnvLines) {
        If ($BeingEdited -eq -1) {
            If (-not ([string]::IsNullOrEmpty($Line))) {
                Write-Host "[$I]" $Line
                $I++
            } Else {
                Write-Host "`n[100] CONFIRM VALUES"
                Write-Host "[101] RESET VALUES"
                Write-Host "[102] EXIT PROGRAM`n"
                Write-Host "+----------+----------+`n"
                Break
            }
        } Else {
            $EditedLine = "[$BeingEdited] " + ($EnvLines[$BeingEdited]).Split('=')[0] + "="
            Write-Host $EditedLine -NoNewline
            Write-Host "??????????" -ForegroundColor DarkYellow
            Break
        }
    }
}

Function UpdateValue {
    Param (
        [string]$Value,
        [int]$Index
    )

    $EnvLines = Get-Content $EnvFilePath
    $I = 0
    ForEach ($Line in $EnvLines) {
        If ($Index -eq $I) {
            $Left = ($Line).Split('=')[0]
            $EnvLines[$I] = $Left + '=' + $Value
            Break
        }
        $I++
    }
    
    Set-Content -Path "./.env.local" -Value $EnvLines
}

Function ResetValues {
    $EnvLines = Get-Content $EnvFilePath
    $ResetLines = New-Object System.Collections.Generic.List[System.Object]

    $I = 0
    $SecondHalf = $False
    ForEach ($Line in $EnvLines) {
        If ([string]::IsNullOrEmpty($Line)) {
            $SecondHalf = $True
            $ResetLines.Add("")
            Continue
        }

        If (-not $SecondHalf) {
            $ResetLines.Add($Line.Split('=')[0] + "=")
        } Else {
            $ResetLines.Add($Line)
        }
    }
    
    Set-Content -Path $EnvFilePath -Value $ResetLines
}

Function ChooseOU {
    $ValidOUs = (Get-ADOrganizationalUnit -SearchBase $Env['SEARCH_BASE'] -Filter * | Select-Object -ExpandProperty DistinguishedName)
    $ValidOUsList = New-Object System.Collections.Generic.List[System.Object]
    ForEach ($ValidOU in $ValidOUs) {

        Write-Host $ValidOU
    }
}

$GatheringInfo = $True

PrintCurrentUser
#ChooseOU

While ($GatheringInfo) {
    $UserInput = Read-Host "Please input your decision"
    If (-not ($UserInput -match "\b[0-8]\b|100|101|102")) {
        PrintCurrentUser
        Write-Host "INVALID INPUT! Please enter a number next to the option you would like." -ForegroundColor Red
        Continue
    }

    Switch -Regex ($UserInput) {
        '\b[0-8]\b' { 
            Write-Host "First switch block being executed..."
            #Write-Host "You've chosen $UserInput!"
            PrintCurrentUser -BeingEdited $UserInput
            $InputTwo = Read-Host "What value would you like to change it to?"
            UpdateValue -Value $InputTwo -Index $UserInput
            PrintCurrentUser
            Break
        }
        '100' { 
            #Write-Host "You've chosen 100!" 
            $GatheringInfo = $False
            Break
        }
        '101' { 
            #Write-Host "You've chosen 101!" 
            ResetValues
            PrintCurrentUser
            Break
        }
        '102' { 
            #Write-Host "You've chosen 102!" 
            Break
        }
    }
}

$TextInfo = (Get-Culture).TextInfo

$Params = @{
    Name = $TextInfo.ToTitleCase(($Env['FIRST_NAME'] + ' ' + $Env['LAST_NAME']))
    SamAccountName = (($Env['FIRST_NAME'].ToLower()[0]) + ($Env['LAST_NAME'].ToLower()))
    GivenName = $Env['FIRST_NAME']
    SurName = $Env['LAST_NAME']
    DisplayName = $TextInfo.ToTitleCase(($Env['FIRST_NAME'] + ' ' + $Env['LAST_NAME']))
    Description = $Env['LOCATION'] + ' ' + $Env['TITLE'] + ', ' + $Env['SHIFT'] + ' Shift'
    EmailAddress = ($Env['FIRST_NAME'].ToLower()) + '.' + ($Env['LAST_NAME'].ToLower()) + '@' + $Env['DOMAIN']
    UserPrincipalName = ($Env['FIRST_NAME'].ToLower()) + '.' + ($Env['LAST_NAME'].ToLower()) + '@' + $Env['DOMAIN']
    ChangePasswordAtLogon = $False
    Enabled = $True
    AccountPassword = (ConvertTo-SecureString -String $Env['ACCOUNT_PASSWORD'] -AsPlainText -Force)
    Path = $Env['EMPLOYEE_OU']
    MobilePhone = $Env['PHONE_NUMBER']
    Title = $Env['TITLE']
    Department = $Env['DEPARTMENT']
    Company = $Env['COMPANY']
    Manager = (Get-ADUser -Filter ("UserPrincipalName -eq '" + ($Env['MANAGER']) +"'"))
}

New-ADUser @Params -OtherAttributes @{
    'proxyAddresses' = 'SMTP:' + ($Env['FIRST_NAME'].ToLower()) + '.' + ($Env['LAST_NAME'].ToLower()) + '@' + $Env['DOMAIN']
}
$Filter = ("Name -eq '" + $Env['GROUP'] + "'")
$Group = Get-ADGroup -Filter $Filter

Start-Sleep -Seconds 5s

$Members = ('CN=' + $TextInfo.ToTitleCase(($Env['FIRST_NAME'] + ' ' + $Env['LAST_NAME'])) + ',' + $Env['EMPLOYEE_OU'])
Add-ADGroupMember -Identity $Group -Members $Members