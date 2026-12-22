# DRAFT — phase-2 age legal text (NOT SHIPPING)

> Status: draft for owner and legal review. **Not wired into the app.** The shipping text stays in
> `CheinUI/Sources/L15Account/LegalCopy.swift` (§10: 城瘾暂不面向未成年人提供注册和使用服务). Do not copy anything from
> here into LegalCopy until legal signs off **and** teen access is turned on by reviewed deployment configuration.
> Basis: handoff/AGE-POLICY.md (bands, gates, CN time policy).

---

## A. 中国大陆(CN)— 14–17 周岁,经监护人授权

### 十、未成年人规则(替换稿)

1. **适用年龄。** 城瘾面向年满 14 周岁的用户。未满 14 周岁的用户不能注册或使用城瘾；如发现账号使用者未满 14 周岁，我们将依法停止提供服务并删除相关信息。
2. **监护人授权。** 年满 14 周岁、未满 18 周岁的用户，需由其父母或其他监护人在城瘾内完成一次授权后，才能报名活动、加入俱乐部或下单付款。监护人可随时在「设置 → 未成年模式」查看或撤回授权；撤回后相关功能立即停止。
3. **报名活动。** 未成年用户只能报名由主办方标注为「适合家庭/青少年」的活动，且须由监护人一同报名。
4. **不开放的功能。** 未成年用户不能向非好友发送私信，不能公开展示位置，不能使用商家端，不能在创作工坊公开发布作品。
5. **时长与时段。** 依照《移动互联网未成年人模式建设指南》：未满 16 周岁每日使用不超过 60 分钟，16–17 周岁不超过 120 分钟；每连续使用 30 分钟提醒休息一次；每日 22:00 至次日 06:00 不提供服务。监护人可以调整以上设置。
6. **我们收集的信息。** 为判断年龄，我们只在设备上使用出生日期，服务器仅保存年龄段和满 18 周岁的日期，不保存完整出生日期。监护人授权所需的监护人姓名、关系和手机号仅用于授权和活动当天的联系。具体见《儿童个人信息保护规则》。
7. **满 18 周岁。** 用户年满 18 周岁当天，未成年人模式自动结束，监护人授权随之失效。

### 开始之前 → 未成年人保护(同意页一行)

> 未满 14 周岁暂不能注册；14–17 周岁需要监护人授权后报名。

(App 端草稿字符串在 `L01AgeCopy.consentMinor`,仅 teen access 打开时显示。)

---

## B. United States (US) — ages 13–17

### 10. Rules for minors (replacement draft)

1. **Who can use Chein.** Chein is for people 13 and older. People under 13 may not create an account or use Chein. If
   we learn that an account belongs to someone under 13, we will close it and delete its information as required by
   law (including COPPA).
2. **Age information.** We ask the App Store for your age range (Declared Age Range) and, where that is not available,
   for your date of birth. The date of birth is used on your device only. Our servers keep only your age range and the
   date you turn 18. If you decline to share your age, Chein treats you as under 18.
3. **Parental consent.** If you are 13 to 17, paid purchases need your parent's or guardian's approval through the App
   Store. Where state law requires it (for example Texas), your parent or guardian may also need to approve significant
   changes to the app and can withdraw consent at any time. Withdrawn consent stops the app from opening on your device.
4. **Events.** You can sign up only for events the organizer marked as family-friendly.
5. **Features not available under 18.** Sending direct messages to people you are not connected with, showing your
   location publicly, the merchant side, and publishing in Studio.
6. **Turning 18.** These limits end automatically on your 18th birthday.

### Before you start → Protecting minors (consent row)

> Under 13s can't sign up; ages 13–17 need a parent's permission.

---

## Open questions for legal

- CN: does 14 match the owner's intended minimum, given that the CAC guideline also covers under-8 and 8–15 bands for
  content? The app will not admit under-14s at all.
- CN: is guardian co-registration required for every event, or only events with physical risk or overnight stays?
- US: confirm the Texas SB 2420 status (injunction December 2025; reported effective 4 June 2026), Utah and Louisiana
  2026 laws, and whether any state requires a verifiable parental consent flow beyond the App Store's.
- Both: the pre-existing server `ums_member.birthday` column conflicts with "no full birth date server-side". Retire it?
- Both: the 儿童个人信息保护规则 / Children's Personal Information Rules document must be rewritten for the 14–17 / 13–17
  bands. It currently assumes an 18+ service.
