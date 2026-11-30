//+------------------------------------------------------------------+
//| ea_reversal_confirm v1.2 (30 พ.ย. 2569) — เข้าที่จุดกลับตัวหลังมีสัญญาณยืนยันหลายชั้น ทั้ง Buy/Sell |
//|   Sell (ค่าเริ่ม) = กลับตัวจากขาขึ้นเป็นขาลง: ZigZag ทำ Higher High (TOP) → |
//|   Lower High → ปิดหลุด swing low ระหว่าง TOP กับ LH + MACD ใต้ signal +   |
//|   ราคา/EMA เร็วอยู่ใต้ EMA ช้า · SL เหนือ LH · แสดง ZigZag/EMA/MACD บนกราฟ |
//| magic : 20261130  · symbol/tf ที่ออกแบบ : ยังไม่กำหนด (ใช้ได้ทุกสัญลักษณ์)  |
//| ทำไม  : ผู้ใช้ "เน้นชัวร์" → รอยืนยันก่อนเข้า ลดสัญญาณหลอก แลกกับเข้าช้า |
//|         เงื่อนไข: เทรนด์ใหญ่ (EMA บน TF ใหญ่) + RSI ตัดกลับจากโซน 30/70  |
//|         ภายใน N แท่ง + แท่งยืนยัน (ปิดเหนือ high / ใต้ low แท่งก่อน)     |
//| INPUT : InpPaperMode=true (จำลอง ไม่ส่งคำสั่งจริง) · InpDirection=ทั้งสองฝั่ง |
//|         TrendTF=H4 EMA200 · RSI14 30/70 · window 3 แท่ง · SL ใต้/เหนือ swing |
//|         5 แท่ง + 0.2 ATR · TP = 2R                                        |
//| RISK  : 0.5% ของ equity ต่อออเดอร์ · ขาดทุนต่อวันสูงสุด 2% · 1 ออเดอร์ต่อสัญลักษณ์ |
//|         spread ไม่เกิน 30 points · ทุกออเดอร์มี SL · lot ต่ำกว่า min = ไม่เข้า |
//|         บัญชีจริง (REAL) บังคับ paper เสมอ ถ้า InpAllowRealAccount=false     |
//| TEST  : ใน Strategy Tester ตั้ง InpPaperMode=false เพื่อให้ได้รายงานของ Tester |
//|         v1.0 XAUUSD H1: IS 2024-25 PF 1.21 · OOS 2026 PF 0.79 (ไม่ผ่าน)   |
//|         ดู Reports/ea_reversal_confirm_XAUUSD_H1_*                         |
//| CHANGELOG                                                        |
//|   v1.2 (30 พ.ย. 69) Sell แบบใหม่ "TOP reversal" (InpSellMode) เพราะ Sell |
//|        แบบ RSI ชนะแค่ 13–26% · เพิ่ม ZigZag/EMA20/EMA50/MACD แสดงบนกราฟ   |
//|        + วาดป้าย TOP / LH / เส้นหลุด / ลูกศรเข้า · Buy เหมือน v1.1        |
//|   v1.1 (30 พ.ย. 69) ไม่เข้าเมื่ออยู่นอกเวลาเทรดของสัญลักษณ์ หรือใกล้เปิด/ปิด |
//|        session น้อยกว่า InpSessionBufferMin นาที (v1.0 โดน retcode 10018) |
//|   v1.0 (30 พ.ย. 69) เวอร์ชันแรก · paper mode + log CSV               |
//+------------------------------------------------------------------+
#property copyright "ClaudeEATrade"
#property version   "1.2"
#property strict
#property tester_indicator "Examples\\ZigZag.ex5"

#include <Trade\Trade.mqh>

enum ENUM_SELL_MODE
  {
   SELL_RSI_PULLBACK = 0, // แบบเดิม v1.1: RSI ตัดลงจาก 70 ในเทรนด์ขาลง
   SELL_TOP_REVERSAL = 1  // กลับตัวจากขาขึ้นเป็นขาลง (ZigZag + MACD + EMA)
  };

enum ENUM_DIR
  {
   DIR_BUY_ONLY  = 0, // Buy อย่างเดียว
   DIR_SELL_ONLY = 1, // Sell อย่างเดียว
   DIR_BOTH      = 2  // ทั้งสองฝั่ง
  };

input group "โหมด"
input bool     InpPaperMode        = true;      // true = จำลอง ไม่ส่งคำสั่งจริง
input bool     InpAllowRealAccount = false;     // false = บัญชีจริงบังคับ paper เสมอ
input ENUM_DIR InpDirection        = DIR_BOTH;  // ฝั่งที่เปิดได้

input group "สัญญาณ"
input bool            InpUseTrendFilter = true;      // กรองด้วยเทรนด์ TF ใหญ่
input ENUM_TIMEFRAMES InpTrendTF        = PERIOD_H4; // TF ของเทรนด์
input int             InpTrendEMA       = 200;       // EMA เทรนด์
input int             InpRSIPeriod      = 14;        // RSI period
input double          InpRSILow         = 30;        // โซน oversold
input double          InpRSIHigh        = 70;        // โซน overbought
input int             InpSignalWindow   = 3;         // RSI ต้องตัดกลับภายในกี่แท่งล่าสุด
input bool            InpUseBarConfirm  = true;      // ต้องมีแท่งยืนยัน

input group "Sell กลับตัวจากขาขึ้น"
input ENUM_SELL_MODE InpSellMode    = SELL_TOP_REVERSAL; // แบบสัญญาณ Sell
input int    InpZZDepth        = 12;    // ZigZag depth
input int    InpZZDeviation    = 5;     // ZigZag deviation
input int    InpZZBackstep     = 3;     // ZigZag backstep
input int    InpZZLookback     = 300;   // หา pivot ย้อนกี่แท่ง
input int    InpBreakWindow    = 3;     // หลุด swing low ต้องเกิดภายในกี่แท่งล่าสุด
input bool   InpReqHigherLow   = true;  // ก่อน TOP ต้องเป็นขาขึ้นจริง (low ยกตัว)
input int    InpEMAFast        = 20;    // EMA เร็ว
input int    InpEMASlow        = 50;    // EMA ช้า
input bool   InpReqEMACross    = true;  // ต้องมี EMA เร็ว < EMA ช้า
input int    InpMACDFast       = 12;    // MACD fast
input int    InpMACDSlow       = 26;    // MACD slow
input int    InpMACDSignal     = 9;     // MACD signal
input bool   InpReqMACDCross   = true;  // ต้องมี MACD main < signal
input bool   InpReqMACDDiverg  = false; // ต้องมี bearish divergence ที่ TOP

input group "แสดงผล"
input bool   InpShowIndicators = true;  // แสดง ZigZag / EMA / MACD บนกราฟ
input bool   InpDrawSignals    = true;  // วาดป้าย TOP / LH / เส้นหลุด / ลูกศร

input group "SL / TP"
input int    InpSwingBars   = 5;    // หา swing low/high ย้อนกี่แท่ง
input int    InpATRPeriod   = 14;   // ATR period
input double InpSLBufferATR = 0.2;  // ระยะเผื่อ SL (เท่าของ ATR)
input double InpRR          = 2.0;  // TP = กี่เท่าของระยะ SL

input group "ความเสี่ยง"
input double InpRiskPct         = 0.5;      // % ของ equity ที่ยอมเสียต่อออเดอร์
input double InpMaxDailyLossPct = 2.0;      // หยุดเปิดใหม่เมื่อขาดทุนวันนี้ถึง % นี้
input int    InpMaxSpread       = 30;       // ไม่เปิดถ้า spread (points) เกินนี้
input int    InpSessionBufferMin = 5;       // ไม่เปิดถ้าห่างจากเปิด/ปิด session น้อยกว่า (นาที)
input long   InpMagic           = 20261130; // magic number
input bool   InpLogCSV          = true;     // บันทึก CSV ใน MQL5\Files

//--- ตัวแปรภายใน
CTrade   trade;
int      hRSI = INVALID_HANDLE, hATR = INVALID_HANDLE, hEMA = INVALID_HANDLE;
int      hZZ = INVALID_HANDLE, hEMAf = INVALID_HANDLE, hEMAs = INVALID_HANDLE, hMACD = INVALID_HANDLE;
bool     g_paper = true;
string   g_addedInd[];          // ชื่อ indicator ที่ EA เพิ่มลงกราฟ (ลบตอนถอด)
int      g_addedWin[];
double   g_sellSLRef = 0;       // ราคา LH ที่ใช้วาง SL ของ Sell แบบ TOP reversal
datetime g_usedBreak = 0;       // เวลา swing low ที่ใช้แล้ว (สัญญาณเดียวใช้ครั้งเดียว)

struct Pivot
  {
   int      bar;
   double   price;
   bool     isHigh;
   datetime time;
  };

struct VPos
  {
   bool              active;
   ENUM_ORDER_TYPE   type;
   double            entry, sl, tp, lot;
   datetime          time;
  };
VPos     g_vp;

double   g_paperBal = 0;
int      g_trades = 0, g_wins = 0;
double   g_grossWin = 0, g_grossLoss = 0, g_peak = 0, g_maxDD = 0;
datetime g_day = 0;
double   g_dayStartEq = 0;
datetime g_usedCrossUp = 0, g_usedCrossDn = 0;

//+------------------------------------------------------------------+
int OnInit()
  {
   if(InpRiskPct <= 0 || InpRiskPct > 5 || InpRR <= 0 || InpSwingBars < 2 ||
      InpSignalWindow < 1 || InpRSILow >= InpRSIHigh || InpMaxDailyLossPct <= 0)
      return INIT_PARAMETERS_INCORRECT;

   bool tester = (bool)MQLInfoInteger(MQL_TESTER);
   bool isReal = (AccountInfoInteger(ACCOUNT_TRADE_MODE) == ACCOUNT_TRADE_MODE_REAL);
   g_paper = InpPaperMode;
   if(!tester && isReal && !InpAllowRealAccount && !g_paper)
     {
      Print("REAL account and InpAllowRealAccount=false -> forced PAPER mode");
      g_paper = true;
     }

   hRSI = iRSI(_Symbol, _Period, InpRSIPeriod, PRICE_CLOSE);
   hATR = iATR(_Symbol, _Period, InpATRPeriod);
   hEMA = iMA(_Symbol, InpTrendTF, InpTrendEMA, 0, MODE_EMA, PRICE_CLOSE);
   hZZ   = iCustom(_Symbol, _Period, "Examples\\ZigZag", InpZZDepth, InpZZDeviation, InpZZBackstep);
   hEMAf = iMA(_Symbol, _Period, InpEMAFast, 0, MODE_EMA, PRICE_CLOSE);
   hEMAs = iMA(_Symbol, _Period, InpEMASlow, 0, MODE_EMA, PRICE_CLOSE);
   hMACD = iMACD(_Symbol, _Period, InpMACDFast, InpMACDSlow, InpMACDSignal, PRICE_CLOSE);
   if(hRSI == INVALID_HANDLE || hATR == INVALID_HANDLE || hEMA == INVALID_HANDLE ||
      hZZ == INVALID_HANDLE || hEMAf == INVALID_HANDLE || hEMAs == INVALID_HANDLE || hMACD == INVALID_HANDLE)
     {
      Print("indicator handle failed");
      return INIT_FAILED;
     }
   if(InpShowIndicators && !tester)
     {
      AddInd(0, hZZ);
      AddInd(0, hEMAf);
      AddInd(0, hEMAs);
      AddInd((int)ChartGetInteger(0, CHART_WINDOWS_TOTAL), hMACD);
     }

   trade.SetExpertMagicNumber(InpMagic);
   trade.SetTypeFillingBySymbol(_Symbol);
   trade.SetDeviationInPoints(10);

   ZeroMemory(g_vp);
   g_vp.active = false;
   g_paperBal  = AccountInfoDouble(ACCOUNT_BALANCE);
   g_peak      = g_paperBal;

   ENUM_ACCOUNT_MARGIN_MODE mm = (ENUM_ACCOUNT_MARGIN_MODE)AccountInfoInteger(ACCOUNT_MARGIN_MODE);
   PrintFormat("init mode=%s tester=%s account=%s margin=%s digits=%d point=%g stops_level=%d vol_min=%g step=%g max=%g",
               g_paper ? "PAPER" : "REAL-ORDERS", tester ? "yes" : "no",
               isReal ? "REAL" : "DEMO/CONTEST",
               mm == ACCOUNT_MARGIN_MODE_RETAIL_HEDGING ? "hedging" : "netting/exchange",
               _Digits, _Point,
               (int)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL),
               SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN),
               SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP),
               SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX));
   ShowStatus();
   return INIT_SUCCEEDED;
  }

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   if(hRSI != INVALID_HANDLE) IndicatorRelease(hRSI);
   if(hATR != INVALID_HANDLE) IndicatorRelease(hATR);
   if(hEMA != INVALID_HANDLE) IndicatorRelease(hEMA);
   for(int i = ArraySize(g_addedInd) - 1; i >= 0; i--)
      ChartIndicatorDelete(0, g_addedWin[i], g_addedInd[i]);
   if(hZZ   != INVALID_HANDLE) IndicatorRelease(hZZ);
   if(hEMAf != INVALID_HANDLE) IndicatorRelease(hEMAf);
   if(hEMAs != INVALID_HANDLE) IndicatorRelease(hEMAs);
   if(hMACD != INVALID_HANDLE) IndicatorRelease(hMACD);
   if(reason == REASON_REMOVE)
      ObjectsDeleteAll(0, "rc_");
   if(g_paper)
      PrintFormat("PAPER summary: trades=%d wins=%d net=%.2f PF=%s maxDD=%.2f balance=%.2f open=%s",
                  g_trades, g_wins, g_grossWin - g_grossLoss,
                  g_grossLoss > 0 ? DoubleToString(g_grossWin / g_grossLoss, 2) : "-",
                  g_maxDD, g_paperBal, g_vp.active ? "yes" : "no");
   Comment("");
  }

//+------------------------------------------------------------------+
void OnTick()
  {
   if(g_paper)
      ManagePaper();

   static datetime lastBar = 0;
   datetime bar = iTime(_Symbol, _Period, 0);
   if(bar == 0 || bar == lastBar)
      return;
   lastBar = bar;

   ShowStatus();
   if(HasPosition())
      return;
   if(DailyLossHit())
      return;

   int sig = Signal();
   if(sig != 0)
      TryEnter(sig);
  }

//+------------------------------------------------------------------+
//| +1 = Buy · -1 = Sell · 0 = ไม่มีสัญญาณ (ใช้แท่งที่ปิดแล้วเท่านั้น)   |
//+------------------------------------------------------------------+
int Signal()
  {
   int need = InpSignalWindow + 2;
   double rsi[];
   ArraySetAsSeries(rsi, true);
   if(CopyBuffer(hRSI, 0, 0, need, rsi) < need)
      return 0;

   MqlRates r[];
   ArraySetAsSeries(r, true);
   if(CopyRates(_Symbol, _Period, 0, 3, r) < 3)
      return 0;

   int trend = 0;
   if(InpUseTrendFilter)
     {
      double ema[];
      ArraySetAsSeries(ema, true);
      double tc = iClose(_Symbol, InpTrendTF, 1);
      if(CopyBuffer(hEMA, 0, 1, 1, ema) < 1 || tc <= 0)
         return 0;
      trend = (tc > ema[0]) ? 1 : (tc < ema[0] ? -1 : 0);
     }

   datetime crossUp = 0, crossDn = 0;
   for(int i = 1; i <= InpSignalWindow; i++)
     {
      if(crossUp == 0 && rsi[i + 1] < InpRSILow && rsi[i] >= InpRSILow)
         crossUp = iTime(_Symbol, _Period, i);
      if(crossDn == 0 && rsi[i + 1] > InpRSIHigh && rsi[i] <= InpRSIHigh)
         crossDn = iTime(_Symbol, _Period, i);
     }

   bool barUp   = !InpUseBarConfirm  || r[1].close > r[2].high;
   bool barDn   = !InpUseBarConfirm  || r[1].close < r[2].low;
   bool trendUp = !InpUseTrendFilter || trend == 1;
   bool trendDn = !InpUseTrendFilter || trend == -1;

   if(InpDirection != DIR_SELL_ONLY && crossUp != 0 && crossUp != g_usedCrossUp && barUp && trendUp)
     {
      g_usedCrossUp = crossUp;   // สัญญาณเดียวใช้ได้ครั้งเดียว
      return 1;
     }
   if(InpDirection != DIR_BUY_ONLY)
     {
      if(InpSellMode == SELL_RSI_PULLBACK)
        {
         if(crossDn != 0 && crossDn != g_usedCrossDn && barDn && trendDn)
           {
            g_usedCrossDn = crossDn;
            g_sellSLRef   = 0;
            return -1;
           }
        }
      else if(TopReversalSell())
         return -1;
     }
   return 0;
  }

//+------------------------------------------------------------------+
//| pivot จาก ZigZag เรียงใหม่ → เก่า (ไม่รวมแท่ง 0) · ชนิดเดียวกันติดกันเก็บตัวสุดขั้ว |
//+------------------------------------------------------------------+
int GetPivots(Pivot &pv[])
  {
   ArrayResize(pv, 0);
   double zz[];
   ArraySetAsSeries(zz, true);
   int n = CopyBuffer(hZZ, 0, 1, InpZZLookback, zz);
   if(n <= 0)
      return 0;
   for(int i = 0; i < n; i++)
     {
      double v = zz[i];
      if(v == 0 || v == EMPTY_VALUE)
         continue;
      int bar = i + 1;
      Pivot p;
      p.bar    = bar;
      p.price  = v;
      p.isHigh = MathAbs(v - iHigh(_Symbol, _Period, bar)) <= MathAbs(v - iLow(_Symbol, _Period, bar));
      p.time   = iTime(_Symbol, _Period, bar);
      int s = ArraySize(pv);
      if(s > 0 && pv[s - 1].isHigh == p.isHigh)
        {
         if((p.isHigh && p.price > pv[s - 1].price) || (!p.isHigh && p.price < pv[s - 1].price))
            pv[s - 1] = p;
         continue;
        }
      ArrayResize(pv, s + 1);
      pv[s] = p;
     }
   return ArraySize(pv);
  }

//+------------------------------------------------------------------+
//| Sell เมื่อขาขึ้นกลับเป็นขาลง:                                     |
//|   H2 < TOP (ขาขึ้นทำ high ใหม่) · L2 < L1 (low ยกตัว)               |
//|   LH < TOP (เด้งไม่ผ่าน TOP) · ปิดหลุด L1 ภายใน InpBreakWindow แท่ง  |
//|   + MACD main < signal · ราคาปิดใต้ EMA ช้า · EMA เร็ว < EMA ช้า      |
//+------------------------------------------------------------------+
bool TopReversalSell()
  {
   Pivot pv[];
   if(GetPivots(pv) < 5)
      return false;
   int k = pv[0].isHigh ? 0 : 1;      // low ล่าสุด = ขาลงที่ยังวิ่งอยู่ → ข้าม
   if(k + 4 >= ArraySize(pv))
      return false;
   Pivot lh = pv[k], l1 = pv[k + 1], top = pv[k + 2], l2 = pv[k + 3], h2 = pv[k + 4];
   if(!(lh.isHigh && !l1.isHigh && top.isHigh && !l2.isHigh && h2.isHigh))
      return false;
   if(!(top.price > h2.price && lh.price < top.price))
      return false;
   if(InpReqHigherLow && !(l1.price > l2.price))
      return false;
   if(l1.time == g_usedBreak)
      return false;

   double c1 = iClose(_Symbol, _Period, 1);
   if(c1 >= l1.price)
      return false;
   for(int i = InpBreakWindow + 1; i < lh.bar; i++)   // หลุดครั้งแรกต้องเพิ่งเกิด
      if(iClose(_Symbol, _Period, i) < l1.price)
         return false;

   double mm[], ms[], ef[], es[];
   if(CopyBuffer(hMACD, 0, 1, 1, mm) < 1 || CopyBuffer(hMACD, 1, 1, 1, ms) < 1 ||
      CopyBuffer(hEMAf, 0, 1, 1, ef) < 1 || CopyBuffer(hEMAs, 0, 1, 1, es) < 1)
      return false;
   if(InpReqMACDCross && !(mm[0] < ms[0]))
      return false;
   if(c1 >= es[0])
      return false;
   if(InpReqEMACross && !(ef[0] < es[0]))
      return false;
   if(InpReqMACDDiverg)
     {
      double a[], b[];
      if(CopyBuffer(hMACD, 0, top.bar, 1, a) < 1 || CopyBuffer(hMACD, 0, h2.bar, 1, b) < 1)
         return false;
      if(!(a[0] < b[0]))
         return false;
     }

   g_usedBreak = l1.time;
   g_sellSLRef = lh.price;
   DrawReversal(top, lh, l1);
   return true;
  }

//+------------------------------------------------------------------+
//| วาดบนกราฟ (ข้ามใน Tester แบบไม่มีภาพ)                             |
//+------------------------------------------------------------------+
bool CanDraw()
  {
   if(!InpDrawSignals)
      return false;
   return !(MQLInfoInteger(MQL_TESTER) && !MQLInfoInteger(MQL_VISUAL_MODE));
  }

void TextAt(string name, datetime t, double price, string txt, color clr, ENUM_ANCHOR_POINT anchor)
  {
   if(!ObjectCreate(0, name, OBJ_TEXT, 0, t, price))
      return;
   ObjectSetString(0, name, OBJPROP_TEXT, txt);
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, name, OBJPROP_ANCHOR, anchor);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, 9);
  }

void DrawReversal(const Pivot &top, const Pivot &lh, const Pivot &l1)
  {
   if(!CanDraw())
      return;
   string id = IntegerToString((long)l1.time);
   datetime t1 = iTime(_Symbol, _Period, 1);
   TextAt("rc_top_" + id, top.time, top.price, "TOP", clrRed, ANCHOR_LOWER);
   TextAt("rc_lh_" + id, lh.time, lh.price, "LH", clrOrange, ANCHOR_LOWER);
   TextAt("rc_l1_" + id, l1.time, l1.price, "L1", clrDodgerBlue, ANCHOR_UPPER);
   string ln = "rc_brk_" + id;
   if(ObjectCreate(0, ln, OBJ_TREND, 0, l1.time, l1.price, t1, l1.price))
     {
      ObjectSetInteger(0, ln, OBJPROP_COLOR, clrRed);
      ObjectSetInteger(0, ln, OBJPROP_STYLE, STYLE_DASH);
      ObjectSetInteger(0, ln, OBJPROP_RAY_RIGHT, false);
     }
   TextAt("rc_brkt_" + id, t1, l1.price, "break", clrRed, ANCHOR_LEFT_UPPER);
  }

void DrawEntry(ENUM_ORDER_TYPE type, double price)
  {
   if(!CanDraw())
      return;
   datetime t = iTime(_Symbol, _Period, 0);
   string name = "rc_in_" + IntegerToString((long)t);
   if(ObjectCreate(0, name, type == ORDER_TYPE_BUY ? OBJ_ARROW_BUY : OBJ_ARROW_SELL, 0, t, price))
      ObjectSetInteger(0, name, OBJPROP_COLOR, type == ORDER_TYPE_BUY ? clrLime : clrRed);
  }

void AddInd(int win, int handle)
  {
   if(!ChartIndicatorAdd(0, win, handle))
     {
      PrintFormat("ChartIndicatorAdd failed win=%d err=%d", win, GetLastError());
      return;
     }
   int s = ArraySize(g_addedInd);
   ArrayResize(g_addedInd, s + 1);
   ArrayResize(g_addedWin, s + 1);
   g_addedInd[s] = ChartIndicatorName(0, win, ChartIndicatorsTotal(0, win) - 1);
   g_addedWin[s] = win;
  }

//+------------------------------------------------------------------+
void TryEnter(int sig)
  {
   if(!InTradeSession())
     {
      PrintFormat("skip: outside trade session (buffer %d min)", InpSessionBufferMin);
      return;
     }

   MqlTick t;
   if(!SymbolInfoTick(_Symbol, t))
      return;

   int spread = (int)MathRound((t.ask - t.bid) / _Point);
   if(spread > InpMaxSpread)
     {
      PrintFormat("skip: spread %d > %d", spread, InpMaxSpread);
      return;
     }

   double atr[];
   ArraySetAsSeries(atr, true);
   if(CopyBuffer(hATR, 0, 1, 1, atr) < 1)
      return;
   double buf     = atr[0] * InpSLBufferATR;
   double minDist = (double)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL) * _Point;

   ENUM_ORDER_TYPE type;
   double entry, sl, tp;
   if(sig > 0)
     {
      type  = ORDER_TYPE_BUY;
      entry = t.ask;
      int idx = iLowest(_Symbol, _Period, MODE_LOW, InpSwingBars, 1);
      if(idx < 0)
         return;
      sl = iLow(_Symbol, _Period, idx) - buf;
      if(t.bid - sl < minDist)
         sl = t.bid - minDist;
      tp = entry + InpRR * (entry - sl);
     }
   else
     {
      type  = ORDER_TYPE_SELL;
      entry = t.bid;
      double ref = g_sellSLRef;        // TOP reversal: SL เหนือ Lower High
      if(InpSellMode != SELL_TOP_REVERSAL || ref <= 0)
        {
         int idx = iHighest(_Symbol, _Period, MODE_HIGH, InpSwingBars, 1);
         if(idx < 0)
            return;
         ref = iHigh(_Symbol, _Period, idx);
        }
      sl = ref + buf;
      if(sl - t.ask < minDist)
         sl = t.ask + minDist;
      tp = entry - InpRR * (sl - entry);
     }
   sl = NormalizeDouble(sl, _Digits);
   tp = NormalizeDouble(tp, _Digits);
   if((type == ORDER_TYPE_BUY && sl >= entry) || (type == ORDER_TYPE_SELL && sl <= entry))
      return;

   double lot = CalcLot(type, entry, sl);
   if(lot <= 0)
     {
      Print("skip: lot for this risk is below SYMBOL_VOLUME_MIN");
      return;
     }

   if(g_paper)
     {
      double margin = 0;
      if(OrderCalcMargin(type, _Symbol, lot, entry, margin) && margin > Equity())
        {
         Print("skip: paper margin not enough");
         return;
        }
      g_vp.active = true;
      g_vp.type   = type;
      g_vp.entry  = entry;
      g_vp.sl     = sl;
      g_vp.tp     = tp;
      g_vp.lot    = lot;
      g_vp.time   = TimeCurrent();
      PrintFormat("PAPER OPEN %s lot=%.2f @%s sl=%s tp=%s", type == ORDER_TYPE_BUY ? "BUY" : "SELL",
                  lot, DoubleToString(entry, _Digits), DoubleToString(sl, _Digits), DoubleToString(tp, _Digits));
      LogCSV("OPEN", type, lot, entry, sl, tp, 0, "");
      DrawEntry(type, entry);
     }
   else
     {
      bool ok = (type == ORDER_TYPE_BUY) ? trade.Buy(lot, _Symbol, 0, sl, tp, "rev_confirm")
                                         : trade.Sell(lot, _Symbol, 0, sl, tp, "rev_confirm");
      if(!ok || (trade.ResultRetcode() != TRADE_RETCODE_DONE && trade.ResultRetcode() != TRADE_RETCODE_PLACED))
         PrintFormat("%s fail retcode=%u %s", type == ORDER_TYPE_BUY ? "buy" : "sell",
                     trade.ResultRetcode(), trade.ResultRetcodeDescription());
      else
        {
         LogCSV("OPEN", type, lot, trade.ResultPrice(), sl, tp, 0, "ticket " + (string)trade.ResultOrder());
         DrawEntry(type, trade.ResultPrice());
        }
     }
  }

//+------------------------------------------------------------------+
//| จำลองการปิดออเดอร์ที่ราคา tick ที่แตะ SL/TP (มี gap ได้ = ใกล้ของจริง) |
//+------------------------------------------------------------------+
void ManagePaper()
  {
   if(!g_vp.active)
      return;
   MqlTick t;
   if(!SymbolInfoTick(_Symbol, t))
      return;

   double px;
   bool hitSL, hitTP;
   if(g_vp.type == ORDER_TYPE_BUY)
     {
      px = t.bid;
      hitSL = px <= g_vp.sl;
      hitTP = px >= g_vp.tp;
     }
   else
     {
      px = t.ask;
      hitSL = px >= g_vp.sl;
      hitTP = px <= g_vp.tp;
     }
   if(!hitSL && !hitTP)
      return;

   double p = 0;
   if(!OrderCalcProfit(g_vp.type, _Symbol, g_vp.lot, g_vp.entry, px, p))
      return;

   g_paperBal += p;
   g_trades++;
   if(p > 0)
     {
      g_wins++;
      g_grossWin += p;
     }
   else
      g_grossLoss += -p;
   g_peak  = MathMax(g_peak, g_paperBal);
   g_maxDD = MathMax(g_maxDD, g_peak - g_paperBal);
   g_vp.active = false;

   PrintFormat("PAPER CLOSE %s %s @%s profit=%.2f balance=%.2f", hitSL ? "SL" : "TP",
               g_vp.type == ORDER_TYPE_BUY ? "BUY" : "SELL", DoubleToString(px, _Digits), p, g_paperBal);
   LogCSV("CLOSE", g_vp.type, g_vp.lot, px, g_vp.sl, g_vp.tp, p, hitSL ? "SL" : "TP");
   ShowStatus();
  }

//+------------------------------------------------------------------+
double VirtualPL()
  {
   if(!g_vp.active)
      return 0;
   MqlTick t;
   if(!SymbolInfoTick(_Symbol, t))
      return 0;
   double px = (g_vp.type == ORDER_TYPE_BUY) ? t.bid : t.ask;
   double p = 0;
   if(!OrderCalcProfit(g_vp.type, _Symbol, g_vp.lot, g_vp.entry, px, p))
      return 0;
   return p;
  }

double Equity()
  {
   if(g_paper)
      return g_paperBal + VirtualPL();
   return AccountInfoDouble(ACCOUNT_EQUITY);
  }

bool HasPosition()
  {
   if(g_paper)
      return g_vp.active;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong tk = PositionGetTicket(i);
      if(tk == 0)
         continue;
      if(PositionGetString(POSITION_SYMBOL) == _Symbol && PositionGetInteger(POSITION_MAGIC) == InpMagic)
         return true;
     }
   return false;
  }

//+------------------------------------------------------------------+
//| อยู่ในเวลาเทรดของสัญลักษณ์ และห่างจากขอบ session ≥ buffer หรือไม่  |
//| session ที่ต่อกันข้ามเที่ยงคืน (จบ 24:00 / เริ่ม 00:00) นับต่อเนื่อง  |
//+------------------------------------------------------------------+
bool InTradeSession()
  {
   if(SymbolInfoInteger(_Symbol, SYMBOL_TRADE_MODE) != SYMBOL_TRADE_MODE_FULL)
      return false;

   datetime now = TimeCurrent();
   MqlDateTime dt;
   TimeToStruct(now, dt);
   int secs = dt.hour * 3600 + dt.min * 60 + dt.sec;
   int buf  = MathMax(0, InpSessionBufferMin) * 60;

   datetime from, to;
   for(uint i = 0; SymbolInfoSessionTrade(_Symbol, (ENUM_DAY_OF_WEEK)dt.day_of_week, i, from, to); i++)
     {
      int f = (int)from, e = (int)to;
      if(secs < f || secs >= e)
         continue;
      // ไม่ต้องเว้น buffer ที่ขอบเที่ยงคืนถ้า session ต่อเนื่องข้ามวัน
      bool openEdge  = (f == 0)     ? false : true;
      bool closeEdge = (e >= 86400) ? false : true;
      if(openEdge && secs - f < buf)
         return false;
      if(closeEdge && e - secs < buf)
         return false;
      return true;
     }
   return false;
  }

bool DailyLossHit()
  {
   MqlDateTime dt;
   TimeCurrent(dt);
   dt.hour = 0;
   dt.min  = 0;
   dt.sec  = 0;
   datetime d = StructToTime(dt);
   if(d != g_day)
     {
      g_day = d;
      g_dayStartEq = Equity();
     }
   return Equity() < g_dayStartEq * (1.0 - InpMaxDailyLossPct / 100.0);
  }

//+------------------------------------------------------------------+
//| lot = (equity × risk%) ÷ ขาดทุนต่อ 1 lot เมื่อโดน SL · ปัดลงตาม step  |
//+------------------------------------------------------------------+
double CalcLot(ENUM_ORDER_TYPE type, double entry, double sl)
  {
   double loss1 = 0;
   if(!OrderCalcProfit(type, _Symbol, 1.0, entry, sl, loss1))
      return 0;
   loss1 = MathAbs(loss1);
   if(loss1 <= 0)
      return 0;

   double risk = Equity() * InpRiskPct / 100.0;
   double step = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   double vmin = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double vmax = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   if(step <= 0)
      return 0;

   double lot = MathFloor(risk / loss1 / step + 1e-9) * step;
   if(lot < vmin)
      return 0;                       // เสี่ยงเกินที่ตั้งไว้ถ้าใช้ min lot → ไม่เข้า
   lot = MathMin(lot, vmax);
   return NormalizeDouble(lot, VolDigits(step));
  }

int VolDigits(double step)
  {
   int d = 0;
   while(d < 8 && MathAbs(step * MathPow(10, d) - MathRound(step * MathPow(10, d))) > 1e-8)
      d++;
   return d;
  }

//+------------------------------------------------------------------+
void LogCSV(string ev, ENUM_ORDER_TYPE type, double lot, double price,
            double sl, double tp, double profit, string note)
  {
   if(!InpLogCSV)
      return;
   string fn = "ea_reversal_confirm_" + _Symbol + ".csv";
   int h = FileOpen(fn, FILE_READ | FILE_WRITE | FILE_CSV | FILE_ANSI | FILE_SHARE_READ, ',');
   if(h == INVALID_HANDLE)
      return;
   if(FileSize(h) == 0)
      FileWrite(h, "time", "mode", "event", "type", "lot", "price", "sl", "tp", "profit", "balance", "note");
   FileSeek(h, 0, SEEK_END);
   double bal = g_paper ? g_paperBal : AccountInfoDouble(ACCOUNT_BALANCE);
   FileWrite(h, TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS), g_paper ? "PAPER" : "REAL",
             ev, type == ORDER_TYPE_BUY ? "BUY" : "SELL", DoubleToString(lot, 2),
             DoubleToString(price, _Digits), DoubleToString(sl, _Digits), DoubleToString(tp, _Digits),
             DoubleToString(profit, 2), DoubleToString(bal, 2), note);
   FileClose(h);
  }

void ShowStatus()
  {
   if(MQLInfoInteger(MQL_TESTER) && !MQLInfoInteger(MQL_VISUAL_MODE))
      return;
   Comment(StringFormat("ea_reversal_confirm v1.2  [%s]\nmagic %I64d  dir %s\npaper balance %.2f  trades %d  wins %d  open %s",
                        g_paper ? "PAPER - no real orders" : "REAL ORDERS",
                        InpMagic, EnumToString(InpDirection),
                        g_paperBal, g_trades, g_wins, g_vp.active ? "yes" : "no"));
  }
//+------------------------------------------------------------------+
