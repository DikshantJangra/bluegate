import os
import json
import subprocess
import time

sets_dir = "/Users/dikshantjangra/Documents/projects/BLUEGATE/sets"
configs_dir = "/Users/dikshantjangra/Documents/projects/BLUEGATE/configs"
reports_dir = "/Users/dikshantjangra/Documents/projects/BLUEGATE/reports"

def run_backtest(pair, params):
    # Update the set file
    set_file = os.path.join(sets_dir, f"BLUEGATE_{pair}.set")
    
    # Read existing settings to preserve other variables
    settings = {}
    if os.path.exists(set_file):
        with open(set_file, "r") as f:
            for line in f:
                if "=" in line and not line.strip().startswith(";"):
                    k, v = line.strip().split("=", 1)
                    settings[k] = v
                    
    # Merge parameter updates
    for k, v in params.items():
        settings[k] = str(v)
        
    # Write updated set file
    with open(set_file, "w") as f:
        for k, v in settings.items():
            f.write(f"{k}={v}\n")
            
    # Regenerate config INI
    subprocess.run(["./gen_configs.sh"], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    
    # Remove old result json to ensure fresh run
    res_path = os.path.join(reports_dir, f"BLUEGATE_{pair}_result.json")
    if os.path.exists(res_path):
        os.remove(res_path)
        
    # Run backtest.sh
    subprocess.run(["./backtest.sh", pair], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    
    # Read results
    if os.path.exists(res_path):
        with open(res_path, "r") as f:
            return json.load(f)
    return None

def optimize_pair(pair):
    print(f"\n================ STARTING OPTIMIZATION FOR {pair} ================")
    
    # Starting parameters
    best_params = {
        "InpRiskPercent": 0.5,
        "InpStrategyFilter": "SMC",
        "InpATRMultiplier": 2.0,
        "InpTPMultiplier": 2.5,
        "InpNYStartHour": 13,
        "InpNYEndHour": 16,
        "InpLondonStartHour": 7,
        "InpLondonEndHour": 10,
        "InpSwingExpiryHours": 48
    }
    
    # If JPY pair, set appropriate session hours as baseline
    if "JPY" in pair:
        best_params["InpLondonStartHour"] = 7
        best_params["InpLondonEndHour"] = 10
        best_params["InpNYStartHour"] = 0
        best_params["InpNYEndHour"] = 0
        
    best_res = run_backtest(pair, best_params)
    if best_res:
        print(f"Baseline: WR={best_res['win_rate']}%, PF={best_res['profit_factor']}, Profit={best_res['profit']}, Trades={best_res['trades']}")
    else:
        print("Baseline failed to return results.")
        return
        
    # Step 1: Strategy Filter (SMC vs ALL)
    print("\n--- Step 1: Strategy Filter ---")
    for strat in ["ALL", "SMC"]:
        if strat == best_params["InpStrategyFilter"]:
            continue
        test_params = best_params.copy()
        test_params["InpStrategyFilter"] = strat
        res = run_backtest(pair, test_params)
        if res:
            print(f"Testing StrategyFilter={strat}: WR={res['win_rate']}%, PF={res['profit_factor']}, Profit={res['profit']}, Trades={res['trades']}")
            # We prioritize net profit and win rate
            if res["profit"] > best_res["profit"] or (res["profit"] == best_res["profit"] and res["win_rate"] > best_res["win_rate"]):
                best_res = res
                best_params = test_params
                
    # Step 2: ATR Multiplier (1.4, 1.8, 2.2)
    print("\n--- Step 2: ATR Multiplier ---")
    for atr in [1.4, 1.8, 2.2]:
        if atr == best_params["InpATRMultiplier"]:
            continue
        test_params = best_params.copy()
        test_params["InpATRMultiplier"] = atr
        res = run_backtest(pair, test_params)
        if res:
            print(f"Testing ATRMultiplier={atr}: WR={res['win_rate']}%, PF={res['profit_factor']}, Profit={res['profit']}, Trades={res['trades']}")
            if res["profit"] > best_res["profit"] or (res["profit"] == best_res["profit"] and res["win_rate"] > best_res["win_rate"]):
                best_res = res
                best_params = test_params

    # Step 3: TP Multiplier (2.0, 2.5, 3.0)
    print("\n--- Step 3: TP Multiplier ---")
    for tp in [2.0, 2.5, 3.0]:
        if tp == best_params["InpTPMultiplier"]:
            continue
        test_params = best_params.copy()
        test_params["InpTPMultiplier"] = tp
        res = run_backtest(pair, test_params)
        if res:
            print(f"Testing TPMultiplier={tp}: WR={res['win_rate']}%, PF={res['profit_factor']}, Profit={res['profit']}, Trades={res['trades']}")
            if res["profit"] > best_res["profit"] or (res["profit"] == best_res["profit"] and res["win_rate"] > best_res["win_rate"]):
                best_res = res
                best_params = test_params

    # Step 4: NY Session Filter (Only if not already disabled as baseline for JPY)
    if "JPY" not in pair:
        print("\n--- Step 4: NY Session ---")
        for ny_start, ny_end in [(0, 0), (13, 16)]:
            if ny_start == best_params["InpNYStartHour"]:
                continue
            test_params = best_params.copy()
            test_params["InpNYStartHour"] = ny_start
            test_params["InpNYEndHour"] = ny_end
            res = run_backtest(pair, test_params)
            if res:
                print(f"Testing NY Session={ny_start}-{ny_end}: WR={res['win_rate']}%, PF={res['profit_factor']}, Profit={res['profit']}, Trades={res['trades']}")
                if res["profit"] > best_res["profit"] or (res["profit"] == best_res["profit"] and res["win_rate"] > best_res["win_rate"]):
                    best_res = res
                    best_params = test_params

    print(f"\n================ OPTIMIZATION COMPLETE FOR {pair} ================")
    print(f"Best Parameters: {best_params}")
    print(f"Best Results: WR={best_res['win_rate']}%, PF={best_res['profit_factor']}, Profit={best_res['profit']}, Trades={best_res['trades']}")
    
    # Save best settings back to the file
    run_backtest(pair, best_params)

if __name__ == "__main__":
    for pair in ["GBPJPY", "USDCHF", "USDJPY", "US30", "NZDUSD"]:
        optimize_pair(pair)
