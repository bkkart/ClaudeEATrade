---
name: mt5-ea
description: Build, review, compile and back-test Expert Advisors (EA) for MetaTrader 5 in MQL5 under this project's rules — standard file header, risk guards, symbol-spec checks, Strategy Tester → demo → live path (live is always the user's step). Use when writing or changing an .mq5/.mqh EA, setting up a back-test or optimisation, reading a tester report, or debugging trade errors (retcodes, invalid stops, filling mode, volume).
---

# MT5 EA (MQL5) — ชุดความรู้เริ่มต้น

> สร้าง 30 พ.ย. 2569 · กติกาหลักอยู่ที่ `CLAUDE.md` (ห้ามเทรดบัญชีจริง · Tester → demo → live โดยผู้ใช้ · ไม่มี secret ในไฟล์)
> ความรู้ในไฟล์นี้เป็นพื้นฐานจากเอกสาร MQL5 ทั่วไป ✅ = ยืนยันบนเครื่องนี้แล้ว · ❓ = ยังไม่ได้ทดสอบจริง — **ทดสอบแล้วค่อยเปลี่ยนเป็น ✅**

## 1. สถานะชุดความรู้
| เรื่อง | สถานะ |
|---|---|
| MT5 ติดตั้งที่ `C:\Program Files\MetaTrader 5\` (terminal64 · MetaEditor64 · metatester64) | ✅ 30 พ.ย. |
| โฟลเดอร์ข้อมูล `%APPDATA%\MetaQuotes\Terminal\D0E8209F77C8CF37AD8BF550E51FF075\MQL5\` | ✅ 30 พ.ย. |
| คอมไพล์จาก command line | ✅ 30 พ.ย. (ดูหัวข้อ 7) |
| รัน Strategy Tester จาก command line (`/config:<ini>`) | ✅ 30 พ.ย. (ตัวอย่าง `Tests/tester_*.ini`) |
| spec สัญลักษณ์ของโบรกเกอร์ที่ใช้ · ประเภทบัญชี hedging / netting | ❓ ต้องตรวจก่อนเขียนกติกา |

## 2. หัวไฟล์มาตรฐาน (ทุก .mq5 / .mqh)
```mql5
//+------------------------------------------------------------------+
//| ea_<ชื่อ> vX.Y (DD MMM YYYY พ.ศ.) — <ทำอะไร หนึ่งบรรทัด>          |
//| magic : <เลขเฉพาะ EA นี้>  · symbol/tf ที่ออกแบบ : <EURUSD M15>    |
//| ทำไม  : <ปัญหา/แนวคิดของกลยุทธ์>                                  |
//| INPUT : <พารามิเตอร์สำคัญ + ค่าเริ่ม + หน่วย>                      |
//| RISK  : <ความเสี่ยงต่อออเดอร์ · ขาดทุนสูงสุดต่อวัน · จำนวนออเดอร์สูงสุด> |
//| TEST  : <ช่วงข้อมูล · โหมด tick · ผลล่าสุด อ้าง Reports/...>       |
//| CHANGELOG                                                        |
//|   vX.Y (DD MMM YY) <เปลี่ยนอะไร ทำไม>                              |
//+------------------------------------------------------------------+
#property copyright "ClaudeEATrade"
#property version   "X.Y"
#property strict
```
- ห้ามใส่เลขบัญชี รหัสผ่าน ชื่อเซิร์ฟเวอร์ ในไฟล์
- `version` ใน `#property` ต้องตรงกับหัวไฟล์

## 3. โครง EA ขั้นต่ำ
```mql5
#include <Trade\Trade.mqh>
input double InpRiskPct   = 0.5;   // % ของ equity ที่ยอมเสียต่อออเดอร์
input int    InpSL_Points = 300;   // stop loss (points)
input int    InpTP_Points = 600;   // take profit (points)
input int    InpMaxSpread = 30;    // ไม่เปิดถ้า spread (points) เกินนี้
input long   InpMagic     = 20261130;

CTrade trade;

int OnInit()
{
   trade.SetExpertMagicNumber(InpMagic);
   trade.SetTypeFillingBySymbol(_Symbol);       // ใช้ filling mode ที่โบรกเกอร์รองรับ
   // ตรวจค่า input ที่เป็นไปไม่ได้ → INIT_PARAMETERS_INCORRECT
   if(InpRiskPct <= 0 || InpSL_Points <= 0) return INIT_PARAMETERS_INCORRECT;
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason) {}

void OnTick()
{
   // ทำงานครั้งเดียวต่อแท่งใหม่ (กันเปิดซ้ำทุก tick)
   static datetime lastBar = 0;
   datetime bar = iTime(_Symbol, _Period, 0);
   if(bar == lastBar) return;
   lastBar = bar;
   // ... เงื่อนไขเข้า / guard ความเสี่ยง / ส่งคำสั่ง ...
}
```

## 4. กติกาความเสี่ยง (บังคับทุก EA)
| guard | ทำอย่างไร |
|---|---|
| ขนาด lot จากความเสี่ยง | lot = (equity × risk%) ÷ (SL เป็นเงินต่อ 1 lot) · ปัดลงตาม `SYMBOL_VOLUME_STEP` · ไม่ต่ำกว่า `SYMBOL_VOLUME_MIN` · ไม่เกิน `SYMBOL_VOLUME_MAX` |
| ทุกออเดอร์มี SL | ห้ามเปิดโดยไม่มี stop loss |
| ระยะ SL/TP | ไม่ต่ำกว่า `SYMBOL_TRADE_STOPS_LEVEL` (points) |
| spread | ไม่เปิดถ้า spread เกิน input |
| ขาดทุนต่อวัน / จำนวนออเดอร์ | หยุดเปิดใหม่เมื่อถึงเพดาน |
| magic number | นับ/ปิดเฉพาะออเดอร์ของ EA ตัวเอง (กรองด้วย magic + symbol) |
| ราคา | ใช้ `SymbolInfoTick()` / `SymbolInfoDouble(_Symbol, SYMBOL_BID/ASK)` · `NormalizeDouble(price, _Digits)` (MQL5 ไม่มีตัวแปร Bid/Ask แบบ MQL4) |

## 5. ตรวจผลคำสั่งเสมอ
```mql5
if(!trade.Buy(lot, _Symbol, 0, sl, tp))
   PrintFormat("buy fail retcode=%u %s", trade.ResultRetcode(), trade.ResultRetcodeDescription());
```
retcode ที่เจอบ่อย: `10009` DONE · `10004` REQUOTE · `10006` REJECT · `10014` INVALID_VOLUME · `10016` INVALID_STOPS · `10018` MARKET_CLOSED · `10019` NO_MONEY · `10030` INVALID_FILL (filling mode ไม่รองรับ)

## 6. เส้นทางทดสอบ (ข้ามขั้นไม่ได้)
| ขั้น | ใครทำ | ผ่านเมื่อ |
|---|---|---|
| 1. คอมไพล์ | AI | 0 error · 0 warning ที่เกี่ยวกับ type/ค่าที่หาย |
| 2. Strategy Tester ย้อนหลัง | AI / ผู้ใช้ | ใช้ "Every tick based on real ticks" · ช่วงข้อมูลยาวพอ · บันทึก net profit, profit factor, max drawdown, จำนวนเทรด ลง `Reports/` |
| 3. forward / out-of-sample | AI / ผู้ใช้ | ผลช่วงที่ไม่ได้ใช้ optimize ไม่ทรุดหนัก (กัน overfit) |
| 4. บัญชีทดลอง (demo) | **ผู้ใช้** | รันจริงอย่างน้อยตามที่ผู้ใช้กำหนด · log ไม่มี error ซ้ำ |
| 5. บัญชีจริง lot เล็ก | **ผู้ใช้เท่านั้น** | — |

## 7. คอมไพล์ / ทดสอบจาก command line (✅ 30 พ.ย. ทั้งคอมไพล์และ Tester)
```bash
"C:/Program Files/MetaTrader 5/MetaEditor64.exe" /compile:"<path>\ea_x.mq5" /log:"<path>\ea_x.log"
"C:/Program Files/MetaTrader 5/terminal64.exe" /config:"<path>\tester.ini"
```
ผลคอมไพล์ดูจากไฟล์ log · ทดสอบผ่านแล้วให้แก้หัวข้อนี้เป็น ✅ พร้อมรูปแบบ ini ที่ใช้ได้จริง
- ✅ คอมไพล์ได้แม้ MetaEditor เปิดค้างอยู่ · ไฟล์ต้องอยู่ใต้ `MQL5\` ของ terminal ถึงหา `#include <Trade\Trade.mqh>` เจอ → คัดลอกไป `Experts\ClaudeEA\` แล้วคอมไพล์ที่นั่น
- ✅ **exit code = 1 แม้คอมไพล์ผ่าน** → ห้ามดู exit code · ให้อ่านบรรทัด `Result: N errors, N warnings` ใน log
- ✅ log เป็น UTF-16LE → อ่านด้วย `iconv -f UTF-16LE -t UTF-8`
- ซอร์สที่มีภาษาไทยบันทึกเป็น UTF-8 **มี BOM** (ไม่มี BOM MetaEditor อาจอ่านเป็น ANSI)
- ✅ Tester: `terminal64.exe /config:<ini>` ตอน terminal ปิดอยู่ · ini ไม่ต้องมี Login/Server (ใช้บัญชีที่ล็อกอินค้างไว้) · `ShutdownTerminal=1` ทำให้คำสั่งรอจนเสร็จ
  - `[Tester]` Expert=`ClaudeEA\ea_x.ex5` (นับจาก MQL5\Experts) · ExpertParameters=`<ไฟล์>.set` (ต้องอยู่ที่ `MQL5\Profiles\Tester\`) · Symbol · Period=H1 · Model=4 (real ticks) · FromDate/ToDate=`YYYY.MM.DD` · Deposit · Currency · Leverage=100 · Report=`Reports\<ชื่อ>` (นับจาก data folder ได้ .htm UTF-16 + png) · ReplaceReport=1
  - .set แบบ `Key=value` ทีละบรรทัด (ASCII) ใช้ได้ · enum ใส่ตัวเลข · timeframe H4 = 16388
- ✅ รายงาน .htm มี **ชื่อเซิร์ฟเวอร์โบรกเกอร์** → ลบออกก่อนคัดลอกเข้า `Reports/` (อ่าน/เขียนแบบ UTF-16)
- ✅ อ่าน "History Quality" ในรายงานเสมอ · ถ้าโบรกเกอร์ไม่มี tick จริงช่วงนั้น Model=4 จะสร้าง tick จาก M1 แทน (ผลเชื่อได้น้อยลง)

## 8. ข้อควรระวัง (เพิ่มเมื่อพบจริง)
| # | เรื่อง |
|---|---|
| 1 | บัญชี **netting** มี position เดียวต่อสัญลักษณ์ · **hedging** มีหลาย position — ตรวจ `ACCOUNT_MARGIN_MODE` ก่อนออกแบบการนับ/ปิดออเดอร์ |
| 2 | ผล back-test ดีเกินจริงจาก overfit / ข้อมูล tick ไม่จริง → ต้องผ่านขั้น 3 เสมอ |
| 3 | spec ต่างกันตามโบรกเกอร์ (digits, contract size, swap, เวลาเซิร์ฟเวอร์) → อย่าฝังค่าคงที่ ใช้ `SymbolInfo*` |
| 5 | สัญลักษณ์มีคำต่อท้ายตามโบรกเกอร์ (เช่น `XAUUSDm`) → ดูชื่อจริงที่ `bases\<server>\history\` ก่อนเขียน ini |
| 6 | แท่งใหม่ตอนตลาดปิด (เปิดวันอาทิตย์ / ช่วงพักรายวันของทอง) → retcode 10018 · ✅ แก้ด้วย `SymbolInfoSessionTrade` + เว้นขอบ session 5 นาที (ดู `InTradeSession()` ใน `Experts/ea_reversal_confirm.mq5`) · session ที่จบ 24:00 / เริ่ม 00:00 คือต่อเนื่องข้ามวัน อย่าเว้นขอบตรงนั้น |
| 8 | เลือกตัวกรอง (เช่น Buy อย่างเดียว) หลังเห็นผล OOS แล้ว = data snooping → ต้องยืนยันด้วยข้อมูลช่วงที่ยังไม่เคยดู |
| 7 | ทอง digits 3 → spread เป็น points สูงกว่า forex มาก · MaxSpread 30 ใช้ไม่ได้ (ใช้ ~400) |
| 4 | paper mode (ออเดอร์สมมติ) บน chart ใช้ดู forward ได้ แต่ใน Strategy Tester ให้ปิด paper → ได้รายงานของ Tester (Tester จำลองอยู่แล้ว) · ตัวอย่าง `Experts/ea_reversal_confirm.mq5` |
