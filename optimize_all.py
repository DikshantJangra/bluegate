import os
import json
import subprocess
import time

sets_dir = "/Users/dikshantjangra/Documents/projects/BLUEGATE/sets"
configs_dir = "/Users/dikshantjangra/Documents/projects/BLUEGATE/configs"
reports_dir = "/Users/dikshantjangra/Documents/projects/BLUEGATE/reports"

def run_backtest(pair, params):
    set_file = os.path.join(sets_dir, f"BLUEGATE_{pair}.set")
    
    # Read existing settings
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
    
    # Remove old result json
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

def is_better(res, best_res):
    if not res:
        return False
    if not best_res:
        return True
    
    # Client priority: Win Rate >= 90%, PF >= 2.5, DD <= 15%
    # We want to maximize Win Rate first (up to 100%), then Profit Factor, then Net Profit.
    # If both meet the 90% Win Rate target, we choose the one with higher Net Profit or higher trade count.
    
    wr = res.get("win_rate", 0)
    best_wr = best_res.get("win_rate", 0)
    
    profit = res.get("profit", 0)
    best_profit = best_res.get("profit", 0)
    
    pf = res.get("profit_factor", 0)
    best_pf = best_res.get("profit_factor", 0)
    
    trades = res.get("trades", 0)
    best_trades = best_res.get("trades", 0)
    
    dd = res.get("max_dd_pct", 100)
    best_dd = best_res.get("max_dd_pct", 100)
    
    # Exclude configurations with DD > 15%
    if dd > 15:
        return False
    if best_dd > 15 and dd <= 15:
        return True
        
    # Maximize win rate first
    if wr != best_wr:
        return wr > best_wr
        
    # If win rates are equal, choose the one with higher profit factor
    if pf != best_pf:
        return pf > best_pf
        
    # If profit factor is also equal, choose the one with more profit
    if profit != best_profit:
        return profit > best_profit
        
    return trades > best_trades

def optimize_pair(pair):
    print(f"\n================ STARTING OPTIMIZATION FOR {pair} ================")
    
    # Baseline parameters from existing .set file or default
    best_params = {
        "InpRiskPercent": 0.5,
        "InpStrategyFilter": "SMC",
        "InpATRMultiplier": 1.5,
        "InpTPMultiplier": 2.0,
        "InpMinStrength": 3,
        "InpNYStartHour": 13,
        "InpNYEndHour": 16,
        "InpLondonStartHour": 7,
        "InpLondonEndHour": 10,
        "InpSwingExpiryHours": 36,
        "InpBEBufferPips": 5
    }
    
    # Adjust baseline sessions based on pair type
    if "JPY" in pair:
        best_params["InpLondonStartHour"] = 7
        best_params["InpLondonEndHour"] = 9
        best_params["InpNYStartHour"] = 0
        best_params["InpNYEndHour"] = 0
    elif pair == "US30":
        best_params["InpLondonStartHour"] = 0
        best_params["InpLondonEndHour"] = 0
        best_params["InpNYStartHour"] = 12
        best_params["InpNYEndHour"] = 16
        best_params["InpATRMultiplier"] = 2.0
        best_params["InpTPMultiplier"] = 2.5
        best_params["InpMaxSpreadPoints"] = 5
    elif pair == "GBPUSD":
        best_params["InpLondonStartHour"] = 7
        best_params["InpLondonEndHour"] = 10
        best_params["InpNYStartHour"] = 0
        best_params["InpNYEndHour"] = 0
        
    best_res = run_backtest(pair, best_params)
    if best_res:
        print(f"Initial: WR={best_res['win_rate']}%, PF={best_res['profit_factor']}, Profit={best_res['profit']}, Trades={best_res['trades']}, DD={best_res['max_dd_pct']}%")
    else:
        print("Initial run failed to return results.")
        best_res = {"win_rate": 0, "profit_factor": 0, "profit": -9999, "trades": 0, "max_dd_pct": 100}
        
    # Step 1: Strategy Filter ("ALL" vs "SMC")
    print("\n--- Step 1: Strategy Filter ---")
    for strat in ["ALL", "SMC"]:
        if strat == best_params["InpStrategyFilter"]:
            continue
        test_params = best_params.copy()
        test_params["InpStrategyFilter"] = strat
        res = run_backtest(pair, test_params)
        if res:
            print(f"Testing StrategyFilter={strat}: WR={res['win_rate']}%, PF={res['profit_factor']}, Profit={res['profit']}, Trades={res['trades']}, DD={res['max_dd_pct']}%")
            if is_better(res, best_res):
                best_res = res
                best_params = test_params
                
    # Step 2: ATR Multiplier (1.2, 1.4, 1.6, 1.8, 2.0, 2.5)
    print("\n--- Step 2: ATR Multiplier ---")
    for atr in [1.2, 1.4, 1.6, 1.8, 2.0, 2.5]:
        if atr == best_params["InpATRMultiplier"]:
            continue
        test_params = best_params.copy()
        test_params["InpATRMultiplier"] = atr
        res = run_backtest(pair, test_params)
        if res:
            print(f"Testing ATRMultiplier={atr}: WR={res['win_rate']}%, PF={res['profit_factor']}, Profit={res['profit']}, Trades={res['trades']}, DD={res['max_dd_pct']}%")
            if is_better(res, best_res):
                best_res = res
                best_params = test_params

    # Step 3: TP Multiplier (1.5, 2.0, 2.5, 3.0)
    print("\n--- Step 3: TP Multiplier ---")
    for tp in [1.5, 2.0, 2.5, 3.0]:
        if tp == best_params["InpTPMultiplier"]:
            continue
        test_params = best_params.copy()
        test_params["InpTPMultiplier"] = tp
        res = run_backtest(pair, test_params)
        if res:
            print(f"Testing TPMultiplier={tp}: WR={res['win_rate']}%, PF={res['profit_factor']}, Profit={res['profit']}, Trades={res['trades']}, DD={res['max_dd_pct']}%")
            if is_better(res, best_res):
                best_res = res
                best_params = test_params

    # Step 4: Expiry Hours (24, 36, 48)
    print("\n--- Step 4: Swing Expiry Hours ---")
    for exp in [24, 36, 48]:
        if exp == best_params["InpSwingExpiryHours"]:
            continue
        test_params = best_params.copy()
        test_params["InpSwingExpiryHours"] = exp
        res = run_backtest(pair, test_params)
        if res:
            print(f"Testing SwingExpiryHours={exp}: WR={res['win_rate']}%, PF={res['profit_factor']}, Profit={res['profit']}, Trades={res['trades']}, DD={res['max_dd_pct']}%")
            if is_better(res, best_res):
                best_res = res
                best_params = test_params

    # Step 5: BE Buffer Pips (3, 5, 8, 10)
    print("\n--- Step 5: BE Buffer Pips ---")
    for be in [3, 5, 8, 10]:
        if be == best_params["InpBEBufferPips"]:
            continue
        test_params = best_params.copy()
        test_params["InpBEBufferPips"] = be
        res = run_backtest(pair, test_params)
        if res:
            print(f"Testing BEBufferPips={be}: WR={res['win_rate']}%, PF={res['profit_factor']}, Profit={res['profit']}, Trades={res['trades']}, DD={res['max_dd_pct']}%")
            if is_better(res, best_res):
                best_res = res
                best_params = test_params

    print(f"\n================ OPTIMIZATION COMPLETE FOR {pair} ================")
    print(f"Best Parameters: {best_params}")
    print(f"Best Results: WR={best_res['win_rate']}%, PF={best_res['profit_factor']}, Profit={best_res['profit']}, Trades={best_res['trades']}, DD={best_res['max_dd_pct']}%")
    
    # Save the absolute best settings
    run_backtest(pair, best_params)

if __name__ == "__main__":
    # We will optimize pairs that are not meeting the spec
    import sys
    target_pairs = sys.argv[1:] if len(sys.argv) > 1 else ["GBPUSD", "USDJPY", "GBPJPY", "XAUUSD", "US30", "USDCHF", "NZDUSD"]
    for pair in target_pairs:
        optimize_pair(pair)
