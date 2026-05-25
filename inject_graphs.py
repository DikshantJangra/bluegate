#!/usr/bin/env python3
import os
import re
import glob

def clean_num(s):
    # Remove spaces and commas
    s = s.replace(" ", "").replace(",", "").strip()
    return float(s)

def format_currency(v):
    return f"${v:,.2f}"

def inject_graphs_for_file(filepath):
    print(f"Processing: {filepath}")
    with open(filepath, "r", encoding="utf-16-le") as f:
        content = f.read()

    # Find the Deals section
    if "Deals</b>" not in content:
        print("  Error: No 'Deals' table found in the report.")
        return

    parts = content.split("Deals</b>")
    deals_html = parts[1]

    # Find all table rows in the deals section
    rows = re.findall(r"<tr[^>]*>(.*?)</tr>", deals_html, re.DOTALL)
    deals = []
    
    for r in rows:
        cells = re.findall(r"<td[^>]*>(.*?)</td>", r, re.DOTALL)
        if len(cells) == 13:
            # Check if index 1 (Deal ID) is an integer
            deal_id_str = re.sub(r"<[^>]+>", "", cells[1]).strip()
            if deal_id_str.isdigit():
                deal_id = int(deal_id_str)
                time_str = re.sub(r"<[^>]+>", "", cells[0]).strip()
                symbol = re.sub(r"<[^>]+>", "", cells[2]).strip()
                deal_type = re.sub(r"<[^>]+>", "", cells[3]).strip()
                direction = re.sub(r"<[^>]+>", "", cells[4]).strip()
                volume = re.sub(r"<[^>]+>", "", cells[5]).strip()
                price = re.sub(r"<[^>]+>", "", cells[6]).strip()
                order = re.sub(r"<[^>]+>", "", cells[7]).strip()
                commission = clean_num(re.sub(r"<[^>]+>", "", cells[8]))
                swap = clean_num(re.sub(r"<[^>]+>", "", cells[9]))
                profit = clean_num(re.sub(r"<[^>]+>", "", cells[10]))
                balance = clean_num(re.sub(r"<[^>]+>", "", cells[11]))
                comment = re.sub(r"<[^>]+>", "", cells[12]).strip()
                
                deals.append({
                    "id": deal_id,
                    "time": time_str,
                    "symbol": symbol,
                    "type": deal_type,
                    "direction": direction,
                    "volume": volume,
                    "price": price,
                    "order": order,
                    "commission": commission,
                    "swap": swap,
                    "profit": profit,
                    "balance": balance,
                    "comment": comment
                })

    if not deals:
        print("  Error: No valid deal rows parsed.")
        return

    print(f"  Parsed {len(deals)} deals.")

    # Sort deals by ID just in case
    deals.sort(key=lambda x: x["id"])

    # Extract balances
    balances = [d["balance"] for d in deals]
    min_bal = min(balances)
    max_bal = max(balances)
    
    # Grid and dimensions
    width = 1000
    height = 380
    pad_left = 80
    pad_right = 50
    pad_top = 40
    pad_bottom = 60
    
    plot_w = width - pad_left - pad_right
    plot_h = height - pad_top - pad_bottom

    # Y scale limits
    if max_bal == min_bal:
        y_min_val = min_bal - 100.0
        y_max_val = max_bal + 100.0
    else:
        diff = max_bal - min_bal
        y_min_val = min_bal - 0.1 * diff
        y_max_val = max_bal + 0.1 * diff

    # Calculate coordinates
    points = []
    n = len(deals)
    for i, d in enumerate(deals):
        x = pad_left + i * plot_w / max(1, n - 1)
        val = d["balance"]
        y = pad_top + plot_h - (val - y_min_val) * plot_h / (y_max_val - y_min_val)
        points.append((x, y, d))

    # Build paths
    line_path_parts = []
    area_path_parts = []
    
    for i, (x, y, d) in enumerate(points):
        cmd = "M" if i == 0 else "L"
        line_path_parts.append(f"{cmd} {x:.2f} {y:.2f}")
        area_path_parts.append(f"{cmd} {x:.2f} {y:.2f}")
        
    line_path = " ".join(line_path_parts)
    # Complete area path to bottom of plot area
    area_path = " ".join(area_path_parts) + f" L {points[-1][0]:.2f} {pad_top + plot_h:.2f} L {points[0][0]:.2f} {pad_top + plot_h:.2f} Z"

    # SVG grid and labels
    grid_lines = []
    grid_labels = []
    for i in range(5):
        val = y_min_val + i * (y_max_val - y_min_val) / 4
        y_pos = pad_top + plot_h - i * plot_h / 4
        
        # Grid line
        grid_lines.append(f'<line x1="{pad_left}" y1="{y_pos:.2f}" x2="{width - pad_right}" y2="{y_pos:.2f}" stroke="#e2e8f0" stroke-width="1" stroke-dasharray="4,4" />')
        
        # Grid label
        grid_labels.append(f'<text x="{pad_left - 12}" y="{y_pos + 4:.2f}" fill="#64748b" font-size="10px" text-anchor="end" font-weight="500">{format_currency(val)}</text>')

    # Vertical grids and X-labels (time-based)
    # We display up to 5 time labels on the X-axis
    x_labels = []
    step = max(1, n // 4)
    for i in range(0, n, step):
        if i >= n:
            break
        x, y, d = points[i]
        date_part = d["time"].split(" ")[0] # Just the date
        grid_lines.append(f'<line x1="{x:.2f}" y1="{pad_top}" x2="{x:.2f}" y2="{pad_top + plot_h}" stroke="#e2e8f0" stroke-width="1" stroke-dasharray="4,4" />')
        x_labels.append(f'<text x="{x:.2f}" y="{pad_top + plot_h + 18}" fill="#64748b" font-size="10px" text-anchor="middle" font-weight="500">{date_part}</text>')

    # Make sure we add a label at the very last point if not already added
    if (n - 1) % step != 0 and n > 1:
        x, y, d = points[-1]
        date_part = d["time"].split(" ")[0]
        x_labels.append(f'<text x="{x:.2f}" y="{pad_top + plot_h + 18}" fill="#64748b" font-size="10px" text-anchor="middle" font-weight="500">{date_part}</text>')

    # Generate dot groups with elegant tooltip cards
    dots_html = []
    for i, (x, y, d) in enumerate(points):
        # Determine tooltip box positioning based on X position to keep it in bounds
        if i < n / 4:
            tx_offset = 12
            text_anchor = "start"
            rect_x = 12
        elif i > n * 3 / 4:
            tx_offset = -192
            text_anchor = "start"
            rect_x = -192
        else:
            tx_offset = -90
            text_anchor = "start"
            rect_x = -90

        profit_str = f"+${d['profit']:.2f}" if d['profit'] > 0 else (f"-${abs(d['profit']):.2f}" if d['profit'] < 0 else "$0.00")
        profit_color = "#34d399" if d['profit'] > 0 else ("#f87171" if d['profit'] < 0 else "#94a3b8")
        
        dots_html.append(f"""
        <g class="dot-group" transform="translate({x:.2f}, {y:.2f})">
          <circle r="4.5" fill="#3b82f6" stroke="#ffffff" stroke-width="2" class="graph-dot" />
          <circle r="15" fill="transparent" class="hover-trigger" style="cursor: pointer;" />
          <g class="tooltip-box">
            <rect x="{rect_x}" y="-85" width="180" height="75" rx="8" fill="#0f172a" filter="url(#shadow)" />
            <text x="{rect_x + 12}" y="-67" fill="#ffffff" font-size="11px" font-weight="700" text-anchor="{text_anchor}">Deal #{d['id']} ({d['type'].upper()})</text>
            <text x="{rect_x + 12}" y="-51" fill="#38bdf8" font-size="11px" font-weight="600" text-anchor="{text_anchor}">Balance: {format_currency(d['balance'])}</text>
            <text x="{rect_x + 12}" y="-36" fill="{profit_color}" font-size="11px" font-weight="600" text-anchor="{text_anchor}">Profit: {profit_str}</text>
            <text x="{rect_x + 12}" y="-22" fill="#94a3b8" font-size="9px" text-anchor="{text_anchor}">{d['time']}</text>
          </g>
        </g>
        """)

    dots_str = "\n".join(dots_html)
    grid_lines_str = "\n".join(grid_lines)
    grid_labels_str = "\n".join(grid_labels)
    x_labels_str = "\n".join(x_labels)

    # Compile the final premium SVG code
    svg_code = f"""
    <div class="premium-chart-container">
      <div class="premium-chart-header">
        <div class="title-group">
          <span class="badge">LIVE PERFORMANCE</span>
          <h2>Interactive Equity Curve</h2>
        </div>
        <div class="metrics-summary">
          <div class="metric-card">
            <span class="label">Initial Capital</span>
            <span class="value">{format_currency(balances[0])}</span>
          </div>
          <div class="metric-card">
            <span class="label">Final Balance</span>
            <span class="value highlight">{format_currency(balances[-1])}</span>
          </div>
          <div class="metric-card">
            <span class="label">Net Growth</span>
            <span class="value positive">+{((balances[-1]/balances[0] - 1)*100):.2f}%</span>
          </div>
        </div>
      </div>
      <svg viewBox="0 0 {width} {height}" width="100%" height="auto" class="equity-svg">
        <defs>
          <linearGradient id="areaGrad" x1="0" y1="0" x2="0" y2="1">
            <stop offset="0%" stop-color="#3b82f6" stop-opacity="0.25"/>
            <stop offset="100%" stop-color="#3b82f6" stop-opacity="0.00"/>
          </linearGradient>
          <filter id="shadow" x="-10%" y="-10%" width="120%" height="120%">
            <feDropShadow dx="0" dy="4" stdDeviation="4" flood-color="#000000" flood-opacity="0.25" />
          </filter>
          <filter id="line-glow" x="-10%" y="-10%" width="120%" height="120%">
            <feDropShadow dx="0" dy="2" stdDeviation="2" flood-color="#3b82f6" flood-opacity="0.4" />
          </filter>
        </defs>
        
        <!-- Grid lines and labels -->
        {grid_lines_str}
        {grid_labels_str}
        {x_labels_str}
        
        <!-- Area under curve -->
        <path d="{area_path}" fill="url(#areaGrad)" />
        
        <!-- Main equity line -->
        <path d="{line_path}" fill="none" stroke="#3b82f6" stroke-width="3" stroke-linecap="round" stroke-linejoin="round" filter="url(#line-glow)" />
        
        <!-- Interactive deal nodes -->
        {dots_str}
      </svg>
    </div>
    """

    # Let's write the modern CSS block to override classic MT5 styles
    modern_css = """
    <link href="https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700&display=swap" rel="stylesheet">
    <style type="text/css">
      body {
        background-color: #f8fafc !important;
        font-family: 'Inter', -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif !important;
        padding: 40px 20px !important;
        margin: 0 !important;
        color: #1e293b !important;
      }
      
      /* Wrapper container */
      div[align="center"] {
        max-width: 1000px;
        margin: 0 auto;
        text-align: left !important;
      }
      
      table {
        border-collapse: separate !important;
        border-spacing: 0 !important;
        width: 100% !important;
        background: #ffffff !important;
        border: 1px solid #e2e8f0 !important;
        border-radius: 12px !important;
        box-shadow: 0 4px 6px -1px rgb(0 0 0 / 0.05), 0 2px 4px -2px rgb(0 0 0 / 0.05) !important;
        overflow: hidden !important;
        padding: 24px !important;
        margin-bottom: 30px !important;
      }
      
      /* Title rows styling */
      tr[align="center"] td {
        padding: 6px 0 !important;
      }
      tr[align="center"] td div {
        font-family: 'Inter', sans-serif !important;
        font-weight: 700 !important;
        color: #0f172a !important;
      }
      
      /* Headers */
      th {
        font-family: 'Inter', sans-serif !important;
        font-weight: 600 !important;
        color: #0f172a !important;
      }
      
      td {
        font-family: 'Inter', sans-serif !important;
        font-size: 13px !important;
        padding: 10px 14px !important;
        border-bottom: 1px solid #f1f5f9 !important;
        color: #334155 !important;
      }
      
      /* Inputs list */
      tr[align="right"] td[align="left"] b {
        font-weight: 500 !important;
        color: #0f172a !important;
        font-family: monospace !important;
        background: #f1f5f9;
        padding: 2px 6px;
        border-radius: 4px;
        font-size: 12px;
      }
      
      /* Table headers */
      tr[bgcolor="#E5F0FC"] {
        background-color: #f1f5f9 !important;
      }
      tr[bgcolor="#E5F0FC"] td {
        font-weight: 600 !important;
        color: #1e293b !important;
        border-bottom: 2px solid #cbd5e1 !important;
        text-transform: uppercase;
        font-size: 11px;
        letter-spacing: 0.05em;
        padding: 12px 14px !important;
      }
      
      /* Alternating row colors for deals */
      tr[bgcolor="#FFFFFF"] { background-color: #ffffff !important; }
      tr[bgcolor="#F7F7F7"] { background-color: #f8fafc !important; }
      
      /* Make rows hoverable */
      tr[bgcolor="#FFFFFF"]:hover, tr[bgcolor="#F7F7F7"]:hover {
        background-color: #f1f5f9 !important;
      }
      
      /* Result stats */
      tr[align="right"] td b {
        color: #0f172a !important;
        font-weight: 600 !important;
      }
      
      /* SVG Equity Curve Premium Card styles */
      .premium-chart-container {
        background: #ffffff;
        border: 1px solid #e2e8f0;
        border-radius: 12px;
        box-shadow: 0 4px 6px -1px rgb(0 0 0 / 0.05), 0 2px 4px -2px rgb(0 0 0 / 0.05);
        padding: 24px;
        margin: 30px 0;
      }
      .premium-chart-header {
        display: flex;
        justify-content: space-between;
        align-items: center;
        margin-bottom: 24px;
        border-bottom: 1px solid #f1f5f9;
        padding-bottom: 16px;
      }
      .title-group h2 {
        margin: 4px 0 0 0;
        font-size: 20px;
        font-weight: 700;
        color: #0f172a;
      }
      .badge {
        font-size: 9px;
        font-weight: 700;
        color: #3b82f6;
        background: #eff6ff;
        padding: 3px 8px;
        border-radius: 9999px;
        letter-spacing: 0.05em;
      }
      .metrics-summary {
        display: flex;
        gap: 16px;
      }
      .metric-card {
        display: flex;
        flex-direction: column;
        align-items: flex-end;
      }
      .metric-card .label {
        font-size: 10px;
        color: #64748b;
        font-weight: 500;
        text-transform: uppercase;
        margin-bottom: 2px;
      }
      .metric-card .value {
        font-size: 16px;
        font-weight: 700;
        color: #0f172a;
      }
      .metric-card .value.highlight {
        color: #3b82f6;
      }
      .metric-card .value.positive {
        color: #10b981;
      }
      
      .equity-svg {
        overflow: visible;
      }
      
      /* Tooltip Styles */
      .tooltip-box {
        visibility: hidden;
        opacity: 0;
        transition: opacity 0.15s ease-in-out, transform 0.15s ease-in-out;
        pointer-events: none;
        transform: translateY(5px);
      }
      .dot-group:hover .tooltip-box {
        visibility: visible;
        opacity: 1;
        transform: translateY(0);
      }
      .graph-dot {
        transition: r 0.12s ease-in-out, fill 0.12s ease-in-out, stroke 0.12s ease-in-out;
      }
      .dot-group:hover .graph-dot {
        r: 6.5px;
        fill: #10b981;
        stroke: #ffffff;
      }
    </style>
    """

    # 1. Replace the old style block
    # Let's match `<style type="text/css">...</style>`
    style_pattern = r"<style type=\"text/css\">.*?</style>"
    content_updated = re.sub(style_pattern, modern_css, content, flags=re.DOTALL)

    # 2. Replace the image placeholder row
    # The image placeholder row: `<tr align="center"> <th colspan="13"><img src="BLUEGATE_EURUSD_backtest.png" ...></th> </tr>`
    img_row_pattern = r"<tr align=\"center\">\s*<th colspan=\"13\"><img[^>]+></th>\s*</tr>"
    
    # We replace it with a full-width row containing our SVG card
    svg_row_html = f"""
    <tr align="center">
      <td colspan="13" style="border: none !important; padding: 0 !important; background: transparent !important;">
        {svg_code}
      </td>
    </tr>
    """
    
    content_updated = re.sub(img_row_pattern, svg_row_html, content_updated, flags=re.DOTALL)

    # Let's save the file back in UTF-16LE with BOM
    with open(filepath, "w", encoding="utf-16-le") as f:
        # Write the UTF-16LE BOM explicitly to ensure Windows/MetaTrader and all browsers render it flawlessly
        f.write('\ufeff')
        f.write(content_updated)

    print(f"  Successfully injected beautiful SVG equity curve and modern dashboard UI into: {filepath}")

def main():
    reports_dir = "/Users/dikshantjangra/Documents/projects/BLUEGATE/reports"
    html_files = glob.glob(os.path.join(reports_dir, "BLUEGATE_*_backtest.html"))
    
    if not html_files:
        print("No HTML reports found.")
        return
        
    print(f"Found {len(html_files)} HTML report files to process.")
    for f in html_files:
        try:
            inject_graphs_for_file(f)
        except Exception as e:
            print(f"Error processing {f}: {e}")

if __name__ == "__main__":
    main()
