window.DEMO_SCENARIOS = {
  "basic": {
    "label": "基础白班",
    "desc": "两个员工一天的白班：一人满勤，一人迟到 10 分钟。",
    "punches": "employee_id,name,timestamp,type,device\nE001,张三,2026-12-28 08:30,in,gate-1\nE001,张三,2026-12-28 17:30,out,gate-1\nE002,李四,2026-12-28 08:40,in,gate-1\nE002,李四,2026-12-28 17:25,out,gate-1",
    "adjust": "",
    "rules": "{\n  \"name\": \"demo-manufacturing-2026-12\",\n  \"shifts\": [\n    { \"id\": \"day\", \"name\": \"白班\", \"start\": \"08:30\", \"end\": \"17:30\", \"break_minutes\": 60, \"break_threshold_min\": 360 },\n    { \"id\": \"night\", \"name\": \"夜班\", \"start\": \"22:00\", \"end\": \"06:00\", \"break_minutes\": 60, \"break_threshold_min\": 360 }\n  ],\n  \"default_shift\": \"day\",\n  \"grace_late_min\": 5,\n  \"grace_early_min\": 5,\n  \"rounding_min\": 15,\n  \"night_start\": \"22:00\",\n  \"night_end\": \"06:00\",\n  \"min_rest_min\": 660,\n  \"max_continuous_min\": 720,\n  \"workweek\": [1, 2, 3, 4, 5],\n  \"holidays\": [\"2026-12-25\"],\n  \"make_up_workdays\": [\"2026-12-26\"]\n}"
  },
  "night_shift": {
    "label": "跨午夜夜班",
    "desc": "22:00 上班、次日 06:00 下班，夜班归属到开始日期并打夜班标签。",
    "punches": "employee_id,name,timestamp,type,device\nE003,王五,2026-12-28 22:00,in,gate-2\nE003,王五,2026-12-29 06:00,out,gate-2",
    "adjust": "",
    "rules": "{\n  \"name\": \"demo-manufacturing-2026-12\",\n  \"shifts\": [\n    { \"id\": \"day\", \"name\": \"白班\", \"start\": \"08:30\", \"end\": \"17:30\", \"break_minutes\": 60, \"break_threshold_min\": 360 },\n    { \"id\": \"night\", \"name\": \"夜班\", \"start\": \"22:00\", \"end\": \"06:00\", \"break_minutes\": 60, \"break_threshold_min\": 360 }\n  ],\n  \"default_shift\": \"day\",\n  \"grace_late_min\": 5,\n  \"grace_early_min\": 5,\n  \"rounding_min\": 15,\n  \"night_start\": \"22:00\",\n  \"night_end\": \"06:00\",\n  \"min_rest_min\": 660,\n  \"max_continuous_min\": 720,\n  \"workweek\": [1, 2, 3, 4, 5],\n  \"holidays\": [\"2026-12-25\"],\n  \"make_up_workdays\": [\"2026-12-26\"]\n}"
  },
  "restday_ot": {
    "label": "休息日加班（有审批）",
    "desc": "周日上班 4 小时，附一条 240 分钟加班审批凭证，全额计休息日加班。",
    "punches": "employee_id,name,timestamp,type,device\nE001,张三,2026-12-27 09:00,in,gate-1\nE001,张三,2026-12-27 13:00,out,gate-1",
    "adjust": "employee_id,date,type,minutes,note\nE001,2026-12-27,ot_approved,240,周日盘库加班已批准",
    "rules": "{\n  \"name\": \"demo-manufacturing-2026-12\",\n  \"shifts\": [\n    { \"id\": \"day\", \"name\": \"白班\", \"start\": \"08:30\", \"end\": \"17:30\", \"break_minutes\": 60, \"break_threshold_min\": 360 },\n    { \"id\": \"night\", \"name\": \"夜班\", \"start\": \"22:00\", \"end\": \"06:00\", \"break_minutes\": 60, \"break_threshold_min\": 360 }\n  ],\n  \"default_shift\": \"day\",\n  \"grace_late_min\": 5,\n  \"grace_early_min\": 5,\n  \"rounding_min\": 15,\n  \"night_start\": \"22:00\",\n  \"night_end\": \"06:00\",\n  \"min_rest_min\": 660,\n  \"max_continuous_min\": 720,\n  \"workweek\": [1, 2, 3, 4, 5],\n  \"holidays\": [\"2026-12-25\"],\n  \"make_up_workdays\": [\"2026-12-26\"]\n}"
  },
  "exceptions": {
    "label": "异常与补卡",
    "desc": "缺下班卡、孤立下班卡、补卡修复、请假抵扣、未审批加班。",
    "punches": "employee_id,name,timestamp,type,device\nE004,赵六,2026-12-28 08:30,in,gate-1\nE005,孙七,2026-12-28 08:30,in,gate-1\nE005,孙七,2026-12-28 17:30,out,gate-1\nE005,孙七,2026-12-28 18:00,in,gate-1\nE005,孙七,2026-12-28 20:30,out,gate-1\nE006,周八,2026-12-28 08:30,in,gate-1\nE006,周八,2026-12-28 08:30,in,gate-1\nE006,周八,2026-12-28 17:30,out,gate-1",
    "adjust": "employee_id,date,type,minutes,note\nE004,2026-12-28,patch_out,1050,忘打卡，主管确认17:30下班",
    "rules": "{\n  \"name\": \"demo-manufacturing-2026-12\",\n  \"shifts\": [\n    { \"id\": \"day\", \"name\": \"白班\", \"start\": \"08:30\", \"end\": \"17:30\", \"break_minutes\": 60, \"break_threshold_min\": 360 },\n    { \"id\": \"night\", \"name\": \"夜班\", \"start\": \"22:00\", \"end\": \"06:00\", \"break_minutes\": 60, \"break_threshold_min\": 360 }\n  ],\n  \"default_shift\": \"day\",\n  \"grace_late_min\": 5,\n  \"grace_early_min\": 5,\n  \"rounding_min\": 15,\n  \"night_start\": \"22:00\",\n  \"night_end\": \"06:00\",\n  \"min_rest_min\": 660,\n  \"max_continuous_min\": 720,\n  \"workweek\": [1, 2, 3, 4, 5],\n  \"holidays\": [\"2026-12-25\"],\n  \"make_up_workdays\": [\"2026-12-26\"]\n}"
  },
  "mixed": {
    "label": "组合场景",
    "desc": "同日白班 + 夜班、请假、部分加班审批、节假日/休息日加班与缺卡。",
    "punches": "employee_id,name,timestamp,type,device\nE101,组合场景,2026-12-28 08:30,in,gate-1\nE101,组合场景,2026-12-28 17:30,out,gate-1\nE101,组合场景,2026-12-28 18:00,in,gate-1\nE101,组合场景,2026-12-28 19:00,out,gate-1\nE101,组合场景,2026-12-28 22:00,in,gate-1\nE101,组合场景,2026-12-29 06:00,out,gate-1\nE102,组合场景,2026-12-25 09:00,in,gate-1\nE102,组合场景,2026-12-25 12:00,out,gate-1\nE102,组合场景,2026-12-27 09:00,in,gate-1\nE102,组合场景,2026-12-27 13:00,out,gate-1\nE103,组合场景,2026-12-29 08:30,in,gate-1",
    "adjust": "employee_id,date,type,minutes,note\nE101,2026-12-28,leave,60,上午请假一小时\nE101,2026-12-28,ot_approved,60,晚间延班已批准\nE102,2026-12-25,ot_approved,180,节假日值班已批准",
    "rules": "{\n  \"name\": \"demo-manufacturing-2026-12\",\n  \"shifts\": [\n    { \"id\": \"day\", \"name\": \"白班\", \"start\": \"08:30\", \"end\": \"17:30\", \"break_minutes\": 60, \"break_threshold_min\": 360 },\n    { \"id\": \"night\", \"name\": \"夜班\", \"start\": \"22:00\", \"end\": \"06:00\", \"break_minutes\": 60, \"break_threshold_min\": 360 }\n  ],\n  \"default_shift\": \"day\",\n  \"grace_late_min\": 5,\n  \"grace_early_min\": 5,\n  \"rounding_min\": 15,\n  \"night_start\": \"22:00\",\n  \"night_end\": \"06:00\",\n  \"min_rest_min\": 660,\n  \"max_continuous_min\": 720,\n  \"workweek\": [1, 2, 3, 4, 5],\n  \"holidays\": [\"2026-12-25\"],\n  \"make_up_workdays\": [\"2026-12-26\"]\n}"
  }
};
