import os

updates = {
    "GBPJPY": {
        "InpRiskPercent": "0.5",
        "InpTPMultiplier": "3.0",
        "InpATRMultiplier": "2.0",
        "InpSwingExpiryHours": "48",
        "InpStrategyFilter": "SMC",
        "InpMinStrength": "3",
        "InpNYStartHour": "13",
        "InpNYEndHour": "16"
    },
    "USDCHF": {
        "InpRiskPercent": "0.5",
        "InpTPMultiplier": "3.0",
        "InpATRMultiplier": "2.0",
        "InpSwingExpiryHours": "48",
        "InpStrategyFilter": "SMC",
        "InpMinStrength": "3",
        "InpNYStartHour": "13",
        "InpNYEndHour": "16"
    },
    "USDJPY": {
        "InpRiskPercent": "0.5",
        "InpTPMultiplier": "3.0",
        "InpATRMultiplier": "2.0",
        "InpSwingExpiryHours": "48",
        "InpStrategyFilter": "SMC",
        "InpMinStrength": "3",
        "InpNYStartHour": "13",
        "InpNYEndHour": "16"
    },
    "NZDUSD": {
        "InpRiskPercent": "0.5",
        "InpTPMultiplier": "3.0",
        "InpATRMultiplier": "2.0",
        "InpSwingExpiryHours": "48",
        "InpStrategyFilter": "SMC",
        "InpMinStrength": "3",
        "InpNYStartHour": "13",
        "InpNYEndHour": "16"
    },
    "US30": {
        "InpRiskPercent": "0.5",
        "InpTPMultiplier": "2.5",
        "InpATRMultiplier": "2.0",
        "InpSwingExpiryHours": "36",
        "InpStrategyFilter": "SMC",
        "InpMinStrength": "3",
        "InpLondonStartHour": "0",
        "InpLondonEndHour": "0",
        "InpNYStartHour": "13",
        "InpNYEndHour": "16"
    },
    "NAS100": {
        "InpRiskPercent": "0.5",
        "InpTPMultiplier": "2.5",
        "InpATRMultiplier": "2.0",
        "InpSwingExpiryHours": "36",
        "InpStrategyFilter": "SMC",
        "InpMinStrength": "3",
        "InpLondonStartHour": "0",
        "InpLondonEndHour": "0",
        "InpNYStartHour": "13",
        "InpNYEndHour": "16"
    },
    "SP500": {
        "InpRiskPercent": "0.5",
        "InpTPMultiplier": "2.5",
        "InpATRMultiplier": "2.0",
        "InpSwingExpiryHours": "36",
        "InpStrategyFilter": "SMC",
        "InpMinStrength": "3",
        "InpLondonStartHour": "0",
        "InpLondonEndHour": "0",
        "InpNYStartHour": "13",
        "InpNYEndHour": "16"
    },
    "Vol10": {
        "InpRiskPercent": "0.5",
        "InpTPMultiplier": "2.5",
        "InpATRMultiplier": "2.0",
        "InpSwingExpiryHours": "48",
        "InpStrategyFilter": "SMC",
        "InpMinStrength": "3"
    },
    "Vol25": {
        "InpRiskPercent": "0.5",
        "InpTPMultiplier": "2.5",
        "InpATRMultiplier": "2.0",
        "InpSwingExpiryHours": "48",
        "InpStrategyFilter": "SMC",
        "InpMinStrength": "3"
    },
    "StepIndex": {
        "InpRiskPercent": "0.5",
        "InpTPMultiplier": "2.5",
        "InpATRMultiplier": "2.0",
        "InpSwingExpiryHours": "48",
        "InpStrategyFilter": "SMC",
        "InpMinStrength": "3"
    },
    "Boom1000": {
        "InpRiskPercent": "0.5",
        "InpTPMultiplier": "2.5",
        "InpATRMultiplier": "2.5",
        "InpSwingExpiryHours": "48",
        "InpStrategyFilter": "SMC",
        "InpMinStrength": "3"
    },
    "EURUSD": {
        "InpStrategyFilter": "SMC",
        "InpMinStrength": "3",
        "InpRiskPercent": "0.5"
    },
    "GBPUSD": {
        "InpStrategyFilter": "SMC",
        "InpMinStrength": "3",
        "InpRiskPercent": "0.5"
    },
    "AUDUSD": {
        "InpStrategyFilter": "SMC",
        "InpMinStrength": "3",
        "InpRiskPercent": "0.5",
        "InpATRMultiplier": "1.5"
    },
    "USDCAD": {
        "InpStrategyFilter": "SMC",
        "InpMinStrength": "3",
        "InpRiskPercent": "0.5",
        "InpATRMultiplier": "1.5"
    }
}

sets_dir = "/Users/dikshantjangra/Documents/projects/BLUEGATE/sets"

for pair, pair_updates in updates.items():
    set_file = os.path.join(sets_dir, f"BLUEGATE_{pair}.set")
    if not os.path.exists(set_file):
        print(f"Skipping {pair} - set file does not exist")
        continue
    
    # Read existing settings
    with open(set_file, "r") as f:
        lines = f.readlines()
    
    settings = {}
    for line in lines:
        if "=" in line and not line.strip().startswith(";"):
            key, val = line.strip().split("=", 1)
            settings[key] = val
    
    # Apply updates
    for key, val in pair_updates.items():
        settings[key] = val
    
    # Write back
    new_lines = []
    # Preserve original order if possible, but write all keys
    keys_written = set()
    for line in lines:
        if "=" in line and not line.strip().startswith(";"):
            key, val = line.strip().split("=", 1)
            if key in settings:
                new_lines.append(f"{key}={settings[key]}\n")
                keys_written.add(key)
        else:
            new_lines.append(line)
            
    # Add any missing keys
    for key, val in settings.items():
        if key not in keys_written:
            # Add before final blank lines or at the end
            new_lines.append(f"{key}={val}\n")
            
    with open(set_file, "w") as f:
        f.writelines(new_lines)
    print(f"Successfully optimized {pair}")
