// ---------------------------------------------------------------------------
// 报告渲染
// ---------------------------------------------------------------------------

///|
/// 把「月数 × 2」格式化为可读月数，如 8 -> `4`，7 -> `3.5`。
/// 负数保留负号，如 -1 -> `-0.5`，-7 -> `-3.5`。
pub fn format_months_x2(months_x2 : Int32) -> String {
  let value = months_x2.to_int64()
  let sign = if value < 0L { "-" } else { "" }
  let abs_x2 = if value < 0L { -value } else { value }
  if abs_x2 % 2L == 0L {
    sign + (abs_x2 / 2L).to_string()
  } else {
    sign + (abs_x2 / 2L).to_string() + ".5"
  }
}

///|
/// 把解除/终止测算结果渲染为 Markdown 报告，便于贴到沟通记录或工单中。
/// 报告展示测算实际采用的补偿月数与工资基数：触发三倍封顶时
/// 月数已按十二年截断、基数已按当地平均工资三倍封顶，报告会
/// 单独列出封顶后基数，不会拿未封顶的平均工资和年限误导核对；
/// 违法解除时展示赔偿金月数（2N）。金额为 0 的项目也列示，
/// 便于审计。日期不合法或最后工作日早于入职日期时附核对提醒。
/// 报告末尾附免责声明。
pub fn render_termination_report(
  estimate : TerminationEstimate,
  start : Date,
  end : Date,
  avg_monthly_cents : Int64,
) -> String {
  let sb = StringBuilder()
  sb.write_string("# 解除/终止劳动合同金额测算\n\n")
  sb.write_string("- 情形：" + estimate.kind.label() + "\n")
  sb.write_string(
    "- 入职日期：" +
    start.to_string() +
    "，最后工作日：" +
    end.to_string() +
    "\n",
  )
  sb.write_string(
    "- 工作年限完整月数：" +
    service_months(start, end).to_string() +
    " 个月\n",
  )
  if estimate.kind == Unlawful {
    sb.write_string(
      "- 赔偿金月数：" +
      format_months_x2(estimate.months_x2) +
      " 个月（2N）\n",
    )
  } else {
    sb.write_string(
      "- 补偿月数：" + format_months_x2(estimate.months_x2) + " 个月\n",
    )
  }
  sb.write_string(
    "- 前十二个月平均工资：" +
    format_yuan(clamp_non_negative(avg_monthly_cents)) +
    " 元\n",
  )
  if estimate.capped {
    sb.write_string(
      "- 已触发三倍封顶：封顶后基数 " +
      format_yuan(estimate.base_cents) +
      " 元/月，年限最高按十二年计算\n",
    )
  } else {
    sb.write_string(
      "- 测算基数：" + format_yuan(estimate.base_cents) + " 元/月\n",
    )
  }
  if !start.is_valid() || !end.is_valid() || end.compare(start) < 0 {
    sb.write_string(
      "- 注意：日期不合法或最后工作日早于入职日期，请核对日期后重新测算\n",
    )
  }
  sb.write_string("\n| 项目 | 金额（元） |\n| --- | ---: |\n")
  match estimate.kind {
    Unlawful =>
      sb.write_string(
        "| 违法解除赔偿金 | " +
        format_yuan(estimate.damages_cents) +
        " |\n",
      )
    NoFaultNotice => {
      sb.write_string(
        "| 经济补偿 | " + format_yuan(estimate.compensation_cents) + " |\n",
      )
      sb.write_string(
        "| 代通知金 | " + format_yuan(estimate.notice_pay_cents) + " |\n",
      )
    }
    _ =>
      sb.write_string(
        "| 经济补偿 | " + format_yuan(estimate.compensation_cents) + " |\n",
      )
  }
  sb.write_string(
    "| **合计** | **" + format_yuan(estimate.total_cents) + "** |\n",
  )
  sb.write_string(
    "\n> 本测算仅供参考，不构成法律意见；实际金额以劳动合同、工资记录" +
    "及当地政策为准。\n",
  )
  sb.to_string()
}
