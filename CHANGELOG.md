# Changelog

MoonLabor 版本演进记录。金额一律以分（Int64）表示；规则依据见 README。

## 2026-12-15

- 验收前自查边界修复：平均工资单个负工资按 0 处理、代通知金不再为负；
  平均工资传入超过十二个月只取最近十二个月（带奖金版一致）；
  年休假折算日历天数按 365 封顶；`format_months_x2` 负数保留负号。
  新增非法输入测试组（负数、超范围、超长数组）。
- 示例程序扩充：新增病假工资下限、产假与生育津贴、中文大写金额演示。
- README 增加英文摘要（English summary）。

## 2026-12-13

- 年终奖等期间性奖金按考核期分摊计入前十二个月平均工资
  （`prorated_bonus_cents` / `average_monthly_wage_with_bonus`）。
- 年休假剩余与跨年结转测算
  （`annual_leave_balance` / `annual_leave_remaining_x2`）。
- README 增加完整 API 表。

## 2026-12-11

- 产假天数、流产产假、生育津贴与单位补足差额测算
  （`maternity_leave_days` / `miscarriage_leave_days` /
  `maternity_allowance_cents` / `maternity_pay`）。
- 中文大写金额格式化（`format_yuan_uppercase`），供解除协议、收据等
  财务票据场景使用。
- 边界测试扩充：封顶、半月折算、零与负数参数等。

## 2026-12-10

- 修复不满整月工作年限的经济补偿折算：六个月以上不满一年按一年、
  不满六个月按半个月（《劳动合同法》第四十七条）。

## 2026-12-09

- 首版：经济补偿 N / N+1 / 2N、加班费、带薪年休假与未休折算、
  试用期工资下限、未签书面劳动合同二倍工资差额、竞业限制补偿下限、
  病假工资下限，以及日期与金额工具函数。
