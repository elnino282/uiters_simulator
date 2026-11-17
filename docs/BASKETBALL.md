# Bóng rổ đối kháng (Basketball Versus) – University Pixel Life

> **17/11/2026: Đối kháng được thiết kế lại thành nhìn ngang 1v1 (mục R, PD-059).** Các mục 0, 3, 4 bên dưới mô tả bản top-down G8/G9.
> **17/11/2026 (đề xuất): mục S thêm âm thanh, kiểu cầu thủ, Đang nóng và vật phẩm (PD-060, đang `Proposed`).**
>
> Ngày 15/11/2026 · Trạng thái: **ĐÃ DUYỆT** · Figma màn 11–19 **đã vẽ kèm prototype** · Audit repo **đã xong** (mục 2).
> Tối 15/11: bỏ Chương 1, game chỉ online; **duyệt PD-044, PD-045, PD-046**; sân là **2 sân phía sau Tòa C**. Lộ trình chung và prompt ở [ONLINE_PLAN.md](ONLINE_PLAN.md).
> Giữ nguyên chế độ **Ném bóng** (kéo chuột để ngắm). Không dùng asset hay code của Basketball Stars.

> Gộp ở bước G0 (15/11) từ `basketball-versus-proposal.md` và `basketball-versus-audit.md` (handoff). Số PD theo repo: PD-044, PD-045, PD-046 (handoff ghi PD-038, PD-039, PD-040; xem [ONLINE_PLAN.md](ONLINE_PLAN.md) mục 1).

## Mục lục
- [T. Lối chơi mới theo cơ chế thể loại (G8T, PD-061, 17/11/2026)](#t-lối-chơi-mới-theo-cơ-chế-thể-loại-g8t-pd-061-17112026)
- [S. Âm thanh, kiểu cầu thủ, Đang nóng, Vật phẩm (G8S, đề xuất 17/11/2026)](#s-âm-thanh-kiểu-cầu-thủ-đang-nóng-vật-phẩm-g8s-đề-xuất-17112026)
- [R. Thiết kế lại nhìn ngang (G8R, 17/11/2026)](#r-thiết-kế-lại-nhìn-ngang-g8r-17112026)
- [0. Quyết định đã duyệt (15/11)](#0-quyết-định-đã-duyệt-1511)
- [1. Research: Basketball Stars (MadPuffers, 2019)](#1-research-basketball-stars-madpuffers-2019)
  - [1.1 Lưu ý nhầm tên](#11-lưu-ý-nhầm-tên)
  - [1.2 Thông tin đã xác minh (CrazyGames, Poki)](#12-thông-tin-đã-xác-minh-crazygames-poki)
  - [1.3 Chưa xác minh](#13-chưa-xác-minh)
  - [1.4 Điều học được (chỉ nguyên tắc)](#14-điều-học-được-chỉ-nguyên-tắc)
- [2. Audit repo (15/11)](#2-audit-repo-1511)
  - [2.1 Kết luận nhanh](#21-kết-luận-nhanh)
  - [2.2 Hiện trạng chi tiết](#22-hiện-trạng-chi-tiết)
  - [2.3 Sân bóng rổ trên bản đồ](#23-sân-bóng-rổ-trên-bản-đồ)
  - [2.4 Mức tái sử dụng thực tế](#24-mức-tái-sử-dụng-thực-tế)
  - [2.5 Quyết định của chủ dự án (15/11)](#25-quyết-định-của-chủ-dự-án-1511)
  - [2.6 Ảnh hưởng tới lộ trình](#26-ảnh-hưởng-tới-lộ-trình)
- [3. Gameplay](#3-gameplay)
  - [3.1 Chế độ ở sân](#31-chế-độ-ở-sân)
  - [3.2 Luật trận](#32-luật-trận)
  - [3.3 Hành động và điều khiển](#33-hành-động-và-điều-khiển)
  - [3.4 Bản sắc UIT](#34-bản-sắc-uit)
- [4. Thiết kế kỹ thuật](#4-thiết-kế-kỹ-thuật)
  - [4.1 Góc nhìn top-down 3/4](#41-góc-nhìn-top-down-34)
  - [4.2 Module (không thêm autoload, theo PD-018 / PD-045)](#42-module-không-thêm-autoload-theo-pd-018--pd-045)
  - [4.3 Vật lý bóng](#43-vật-lý-bóng)
  - [4.4 AI](#44-ai)
  - [4.5 Animation (paperdoll 16×32, 4 hướng)](#45-animation-paperdoll-1632-4-hướng)
  - [4.6 Online](#46-online)
- [5. Figma (đã vẽ, 15/11)](#5-figma-đã-vẽ-1511)
- [6. Roadmap (theo ngày; khớp các bước G trong ONLINE_PLAN.md)](#6-roadmap-theo-ngày-khớp-các-bước-g-trong-online_planmd)
  - [Rủi ro](#rủi-ro)
- [7. Còn mở](#7-còn-mở)
- [Nguồn](#nguồn)

---

## T. Lối chơi mới theo cơ chế thể loại (G8T, PD-061, 17/11/2026)

> **Trạng thái: ĐÃ DUYỆT (PD-061).** Mục này thay R.4 (phần ném, úp rổ, chặn, cướp, giao bóng) và R.5 (phím) cho Đối kháng. Làm trước S2/S3 (PD-060).

### T.1 Vì sao làm
Chủ dự án chưa ưng cơ chế G8R. Ví dụ: chỉ cần nhảy khi cầm bóng gần rổ là tự úp rổ; thanh lực giữ J không giống cảm giác của game tham khảo. Yêu cầu: phân tích đầy đủ lối chơi của game đó rồi đưa các chức năng tương ứng vào Đối kháng.

### T.2 Nguồn và giới hạn
- **Nguồn:** bundle `basketball_legends_2019.f.js` trong repo re-host "BasketballStars", đọc tĩnh và chạy thử trong Docker không có mạng ngày 17/11. Báo cáo audit nằm ngoài repo này.
- **Không phải mã nguồn mở:** repo không có giấy phép; đây là game thương mại của MadPuffers bị đăng lại.
- **Chỉ học cơ chế và cách điều khiển.** Code, hằng số, art, âm thanh, tên đội, tên kỹ năng và chữ bình luận đều không dùng. Số liệu tự chỉnh theo sân 600 px của mình.

### T.3 Phân tích: game tham khảo so với G8R và G8T
| Cơ chế | Game tham khảo | G8R | G8T |
|---|---|---|---|
| Phím | Nhảy; một phím Hành động theo ngữ cảnh; Xuống; Siêu; chạm đúp hướng để lướt | J ném, K cướp, W nhảy, Shift lướt, I siêu | W nhảy; **J Hành động**; **S/↓**; I siêu; Shift hoặc chạm đúp để lướt; K là phím cướp phụ |
| Ném | Bấm một lần, không thanh lực; chuẩn theo độ cao lúc thả (đỉnh nhảy), khoảng cách, tốc độ chạy | Giữ J, thả trong vùng xanh | Nhảy rồi bấm J gần đỉnh; ném tại chỗ khi đứng dưới đất |
| Tự ném khi tiếp đất | Có | Không | Có |
| 2/3 điểm | Theo chỗ bật nhảy | Theo chỗ thả bóng | Theo chỗ bật nhảy |
| Úp rổ | Hành động trên không, gần rổ, đủ cao; bay lướt tới vành; có tỉ lệ hụt; không chặn được | Nhảy gần rổ là úp; chặn được | Như game tham khảo |
| Chặn | Tay chặn suốt cú nhảy, chỉ chặn bóng từ phía trước, chống goaltending; chặn bóng vào rổ mình tấn công thì được 2 điểm | Cửa sổ 7 tick | Như game tham khảo |
| Cướp | Trúng chắc chắn trong tầm phía trước; nạn nhân choáng; bóng văng ra; người trên không miễn | Lấy luôn bóng; hụt thì người cướp khựng | Như game tham khảo |
| Xuống | Có bóng là giả ném (giữ); không bóng là thế thủ | Chạm nhanh J để giả ném | Như game tham khảo |
| Hướng nhìn | Luôn nhìn mục tiêu | Theo hướng chạy | Nhìn mục tiêu |
| Vận động | Điều khiển trên không hoàn toàn; khựng khi tiếp đất; giữ nhảy thì nhảy lại | Cú nhảy ném không điều khiển được | Như game tham khảo |
| Mở màn | Tung bóng giữa sân; đội bị ghi điểm giao bóng ở cuối sân mình | Giao bóng ở giữa sân | Như game tham khảo |
| Siêu | Thanh nạp theo thời gian; kỹ năng theo nhân vật | Năng lượng, Siêu ném | Giữ nguyên; kỹ năng theo kiểu cầu thủ ở S2 |
| Không làm | Lưới vật lý, giải đấu, 2v2, hai người cùng máy | — | Giữ lực đẩy giữa hai cầu thủ của G8R |

### T.4 Phím (PC)
| Phím | Có bóng | Không bóng |
|---|---|---|
| A/D, ←/→ | Chạy (chậm hơn); trên không vẫn lái được | Chạy, lùi mà vẫn nhìn người cầm bóng |
| W, ↑, Space, L | Nhảy tấn công (ghi lại chỗ bật nhảy) | Nhảy; tay chặn có hiệu lực suốt cú nhảy |
| **J** | Dưới đất: **ném tại chỗ**. Trên không: **ném**, hoặc **úp rổ** nếu ở trong vùng úp rổ | Dưới đất: **cướp** |
| K | — | Cướp (phím phụ) |
| **S, ↓** | **Giả ném** (giữ) | **Thế thủ** (giữ) |
| Shift, hoặc **chạm đúp** A/D | Lướt | Lướt |
| I | Siêu ném (đầy năng lượng) | — |

Giữ phím nhảy thì nhảy lại ngay khi hết khựng tiếp đất. Dải phím trong trận và trang Cách chơi đã đổi theo bảng này. **Frame Figma 15 (Cách chơi) chưa cập nhật**: còn mở.

### T.5 Luật và số khởi đầu (`match.tres`; số của mình, chỉnh sau khi chơi thử)

**Ném**
- `spread = 0,01 + phạt độ cao + phạt khoảng cách + phạt tốc độ + phạt bị kèm`.
- **Phạt độ cao:** 0 khi chân cao ≥ 80 % đỉnh nhảy (≈ 65 px, khoảng tick 18–44 của cú nhảy 62 tick); tăng dần tới 0,10 khi thả từ mặt sàn.
- **Phạt khoảng cách** (theo |x| tới vành):

  | Khoảng cách | ≤ 60 | ≤ 120 | ≤ 190 | **190–215** (vùng ngọt 3 điểm) | ≤ 300 | xa hơn |
  |---|---|---|---|---|---|---|
  | Phạt | 0 | 0,01 | 0,025 | **0,012** | 0,04 | 0,07 |

- **Phạt tốc độ:** tối đa 0,05 khi chạy hết tốc. **Phạt bị kèm:** tối đa 0,05 khi đối thủ đứng sát (trong 60 px).
- Tung một lần trong khoảng ±spread:
  - |roll| ≤ 0,02 → bay thẳng vào giữa vành;
  - ≤ 0,08 → lệch ngắn hoặc dài `roll × 140` px;
  - lớn hơn → nhắm vành trước hoặc vành sau (±19 px).
  - Vào hay trượt vẫn do vật lý `BallSim`.
- **HOÀN HẢO!** (chất lượng 100) khi spread ≤ 0,02, ví dụ: đứng yên, ở đỉnh nhảy, không bị kèm, cách vành ≤ 120 px.
- **Ném tại chỗ:** đứng lại 8 tick rồi thả từ sàn, nên luôn chịu đủ phạt độ cao.
- **2 hay 3 điểm** theo chỗ bật nhảy.
- **Nhảy có bóng mà không ném** thì tự ném lúc tiếp đất. Bóng bắt được trên không thì giữ khi tiếp đất.

**Úp rổ**
- Bấm J trên không khi |x tới vành| ≤ 70 và chân cao ≥ 35.
- Lướt 16 tick tới vành rồi úp; thành công 90 %.
- Hụt thì bóng dội ra sân (event `brick`, chữ "HỤT!").
- Không gì chặn được khi đã bắt đầu.

**Chặn**
- Suốt cú nhảy không bóng: hai tay là đoạn thẳng từ đỉnh thân (60) tới 120 px trên chân, bán kính 16.
- Chỉ chặn bóng chưa vượt qua người chặn.
- Tay trong vòng 24 px quanh vành và cao ≥ 130 thì không có tác dụng (chống goaltending).
- Chặn được cả khi đối thủ đang lấy đà ném tại chỗ.
- Bóng bị chặn rơi qua vành mà người chặn tấn công: +2 cho người chặn ("CHẶN GHI ĐIỂM!"). Rơi qua vành của người ném: giữ số điểm của cú ném.

**Cướp**
- Lunge 22 tick, trượt tới 4 tick đầu, chạm ở tick 12.
- Trúng mọi đối thủ **đứng dưới đất** trong 44 px phía trước: choáng 54 tick; bóng đang cầm văng ra xa người cướp.
- Người đang trên không, đang Siêu ném hay đang úp rổ thì miễn.
- Hụt chỉ mất thời gian lunge; người chơi không có hồi chiêu. AI chờ 200, 120 hoặc 78 tick giữa hai lần cướp.

**Thế thủ, khựng và mở màn**
- **Thế thủ:** bóng đang bay vào thân thì dội ngược (0,6 tốc độ) và thành bóng tự do; người thế thủ không nhặt bóng.
- **Khựng tiếp đất:** 10 tick (chạy được, không ra đòn). Giả ném nhả ra: 6 tick.
- **Tung bóng:** bóng lên từ giữa sân, cao 90, tốc 330; hai người đứng cách giữa 30 px.
- **Giao bóng sau khi bị ghi điểm:** đội bị ghi điểm đứng cách mép sân của mình 40 px; người ghi điểm ở giữa sân.

### T.6 AI (`ai_*.tres`)
- **Tấn công:**
  - nhảy rồi bấm J ở đỉnh + `release_bias` (Dễ 7, Vừa 2, Khó 0 tick) ± `timing_spread`;
  - nhảy sớm `dunk_takeoff` để bay vào vùng úp rổ rồi bấm J;
  - giả ném bằng S, lướt, nhảy qua người, lùi lại;
  - nhảy khỏi đòn cướp (`evade_rate`).
- **Phòng thủ:**
  - kèm phía trong;
  - cướp bằng J có `steal_wait_ticks`;
  - nhảy theo người ném trong `contest_range`;
  - cắn giả ném (`fake_bite_rate` Dễ 0,8, Vừa 0,5, Khó 0,2; tối đa 3 lần mỗi lượt);
  - thế thủ khi bị lướt tới.
- **Đo 6 trận mỗi cấp, AI đấu AI** (17/11):
  - Dễ: 52 cú ném, 5 úp rổ, 8 chặn, 19 cướp;
  - Vừa: 74 cú ném, 11 úp rổ, 10 chặn, 31 cướp, 1 chặn ghi điểm, 1 úp hụt;
  - Khó: 101 cú ném, 11 úp rổ, 10 chặn, 40 cướp, 41 giả ném.
  - Tỉ lệ vào khoảng 75–80 %. Còn chỉnh sau khi chơi thử.

### T.7 Chơi thử (Cổng T)
Server cục bộ `--dev-login` và cửa sổ game (xem [NETWORK_DEV.md](NETWORK_DEV.md)) → sân sau Tòa C → Chơi Đối kháng.
1. Mở màn có tung bóng: chạy vào giữa và nhảy để giành bóng.
2. W rồi J gần rổ → úp rổ. W gần rổ mà không bấm J → không úp, tự ném khi tiếp đất.
3. W rồi J đúng lúc chuông kêu (đỉnh nhảy) → HOÀN HẢO!. Đứng yên bấm J → ném tại chỗ, kém chuẩn hơn.
4. Bật nhảy ngoài vạch 3 điểm rồi lái vào trong → vẫn được 3.
5. Không bóng, đứng sát trước mặt đối thủ bấm J → đối thủ choáng, bóng văng ra. Đối thủ đang nhảy thì không cướp được.
6. S khi cầm bóng → giả ném (AI dễ cắn). S khi phòng thủ → thế thủ.
7. Nhảy chặn cú ném; nếu bóng bay vào rổ mình tấn công → CHẶN GHI ĐIỂM!.
8. Bị ghi điểm → giao bóng từ cuối sân mình. Chạm đúp A/D → lướt.

### T.8 Còn mở
- **Cân bằng:** tỉ lệ vào khá cao; chặn khá hiếm.
- **Figma:** frame 15 Cách chơi và dải phím cần cập nhật theo T.4.
- **Art:** thế thủ dùng tạm khung 0 của `block`; khựng tiếp đất dùng khung tiếp đất của `jump`.
- **S2/S3** (PD-060) chỉnh kỹ năng theo phím mới.

### T.9 Chỉnh sau chơi thử (G8T-2, PD-062, 18/11)
Chủ dự án chơi thử G8T và yêu cầu chỉnh:

| Vấn đề khi chơi | Đã đổi |
|---|---|
| Cướp chỉ làm choáng, không lấy được bóng | Trúng người cầm bóng thì **người cướp cầm bóng ngay**; nạn nhân choáng 30 tick |
| Nhảy có bóng thì tự ném khi tiếp đất | Nhảy W chỉ là nhảy: tiếp đất **vẫn giữ bóng**. J trên không chỉ để úp rổ sát rổ |
| Muốn có thanh lực để canh, càng xa càng khó | **Giữ J**: bật nhảy nhỏ, con trỏ chạy; **thả trong vùng xanh**. Vùng xanh ±4 tick khi cách rổ ≤ 110 px, hẹp dần tới ±1,4 tick ở 300 px; bị kèm sát còn hẹp hơn (× 0,4–1). Giữ tới 40 tick thì tự ném kém |
| Chặn xong bóng văng ra sau người ném, người ném lại nhặt được | Bóng bật lên rồi **rơi về chỗ người chặn**; người bị chặn không chạm bóng 36 tick (0,6 giây) |
| Bóng nhỏ | Bóng to **gấp 1,5**: bán kính vật lý 9 (`versus_ball.tres`), hình phóng ×1,5. 1,5 không phải bội số nguyên nên điểm ảnh hơi không đều; muốn sắc nét cần vẽ sprite 24 px (cần chủ dự án yêu cầu art) |
| Mượt hơn | Bộ đệm phím 6 tick (bấm J, W, I, K, Shift lúc đang tiếp đất, lunge, giả ném, choáng thì vẫn được thực hiện khi rảnh); tiếp đất 10 → 6 tick; cướp 22 → 16 tick, chạm ở tick 8; hướng nhìn chỉ xoay khi mục tiêu cách > 4 px; `catch_radius` 16 → 20 |

- **Thay T.4 và T.5:**
  - J có bóng dưới đất = **giữ để ném** (thanh lực). Bỏ "ném tại chỗ" và mô hình độ cao lúc thả.
  - Cú nhảy W có bóng không còn tính 2 hay 3 điểm theo chỗ bật nhảy; điểm tính theo chỗ đứng lúc ném.
- **AI:** giữ J tới `sweet_tick + release_bias` (Dễ 2, Vừa 0,5, Khó 0) ± `timing_spread`.
- **Đo 6 trận AI đấu AI mỗi cấp (18/11):**

  | Cấp | Cú ném | Úp rổ | Bàn | Chặn | Cướp | Giả ném |
  |---|---|---|---|---|---|---|
  | Dễ | 62 | 2 | 54 | 1 | 29 | 16 |
  | Vừa | 73 | 12 | 79 | 4 | 34 | 26 |
  | Khó | 90 | 14 | 103 | 2 | 53 | 64 |

  - **Còn mở (cân bằng):** AI Khó gần như luôn thả trúng vùng xanh; AI ít khi chặn (AI thấy cú ném trễ theo `reaction_ticks`); cướp nhiều.

**Chơi thử Cổng T-2:**
1. Giữ J thấy thanh lực. Đứng xa vạch 3 điểm thì vùng xanh hẹp hơn hẳn; đối thủ áp sát cũng hẹp lại.
2. W nhảy có bóng rồi rơi xuống: vẫn cầm bóng. W rồi J sát rổ: úp rổ.
3. J khi không bóng sát trước mặt người cầm bóng: lấy được bóng ngay.
4. Nhảy chặn cú ném: bóng rơi về phía mình và nhặt được trước người ném.
5. Bóng to hơn.
6. Bấm J hoặc W ngay trước khi tiếp đất: động tác ra ngay khi chạm đất.

### T.10 Ném trên không và stamina (G8T-3, PD-063, 18/11)
**Phân tích lỗi "nhảy rồi bấm J không ném được":** không phải lỗi code. Đó là luật PD-062 ("W chỉ để nhảy và úp rổ"). Trong nhánh `JUMP` của `MatchSim._step_athlete`, J chỉ được xét khi `_can_dunk`. Chơi thử cho thấy thiếu động tác nhảy rồi ném, nên G8T-3 thêm vào.

| | Cách chơi |
|---|---|
| **Ném dưới đất** | Giữ J: bật nhảy nhỏ, thanh lực 40 tick, tick ngọt 20 |
| **Ném trên không** | W rồi **giữ J** (ở xa rổ): thanh lực là chính cú nhảy (≈ 62 tick), tick ngọt là **đỉnh nhảy** (≈ 31). Vẫn lái được. Nhả J để ném; chạm đất thì tự ném kém. Vùng xanh hẹp theo khoảng cách và người kèm như ném dưới đất (`air_green_scale` 1,0 để chỉnh riêng) |
| **Úp rổ** | W rồi J sát rổ (≤ 70 px, cao ≥ 35): ưu tiên hơn ném trên không |
| **Lướt** | Tốn 35/100 stamina. Hồi 70/giây sau khi nghỉ 30 tick (0,5 giây), khoảng 1,4 giây là đầy. Lướt được 2 lần liên tiếp, lần 3 bị từ chối (vạch nháy đỏ). Hồi chiêu chỉ còn 12 tick. Stamina không nạp lại khi giao bóng |

- **Vạch stamina:** 28×2 px dưới thẻ tên mỗi cầu thủ, màu đội; xám khi không đủ để lướt; nháy đỏ 20 tick khi bị từ chối.
- **AI:**
  - chỉ lướt khi đủ stamina; mức Khó giữ lại một lần lướt (`dash_reserve` = 2);
  - khi nhảy qua người kèm (không đủ gần để úp rổ) thì ném trên không;
  - nhảy theo cả cú ném trên không.
- **Đo 6 trận AI đấu AI mỗi cấp (18/11):**

  | Cấp | Cú ném | Ném trên không | Úp rổ | Bàn | Chặn | Cướp |
  |---|---|---|---|---|---|---|
  | Dễ | 61 | 1 | 3 | 53 | 2 | 30 |
  | Vừa | 77 | 3 | 9 | 76 | 4 | 30 |
  | Khó | 90 | 0 | 12 | 100 | 4 | 54 |

  AI ít khi ném trên không vì `jump_rate` thấp; còn mở để chỉnh khi cân bằng.

**Chơi thử Cổng T-3:**
1. W rồi giữ J ở xa rổ: thanh lực theo cú nhảy, thả đúng đỉnh (chuông kêu) thì HOÀN HẢO!.
2. Giữ J tới lúc chạm đất: tự ném kém.
3. Sát rổ: W rồi J vẫn úp rổ.
4. Lướt 3 lần liên tiếp: lần 3 không lướt, vạch nháy đỏ; nghỉ khoảng 1,5 giây thì đầy lại.
5. Vạch stamina của AI dưới tên AI.

### T.11 Hệ khắc chế (G8T-4, PD-064, 18/11)
**Nguyên tắc** (rút từ thể loại đối kháng và game thể thao arcade):
1. **Oẳn tù tì:** mỗi lựa chọn thắng một và thua một; không có đòn luôn đúng.
2. **Rủi ro – phần thưởng:** counter đúng lúc được thưởng (năng lượng, chữ, khựng hình); counter sai bị phạt.
3. **Dễ đọc:** mỗi đòn có dấu hiệu trước (tư thế, độ cao cú nhảy, vạch stamina).
4. **Phòng thủ tạo đà lật kèo:** counter nạp năng lượng cho Siêu ném.

| Đòn tấn công | Bị bắt bài bởi | Rủi ro của người bắt bài |
|---|---|---|
| Ném dưới đất (giữ J) | Nhảy chặn; cướp trước khi bật lên | Nhảy sớm thì dính giả ném; cướp hụt thì bị hớ |
| Ném trên không (W, giữ J) | **Nhảy + J/K cướp trên không**; nhảy chặn | Sai lúc thì khựng khi tiếp đất |
| Úp rổ (W, J sát rổ) | **Chặn úp rổ** (tay chạm bóng ở 8 tick cuối của cú lướt) | Hụt thì người úp ghi điểm |
| Lướt có bóng | **Thế thủ: lướt đâm vào thì ngã, mất bóng** | Thế thủ đứng yên, dễ bị ném qua đầu |
| Đứng dẫn bóng | Cướp | **Cướp hụt bị hớ 18 tick** |
| Giả ném (S) | — (là đòn bắt bài người nhảy) | Đứng giả ném lâu dễ bị cướp |
| Siêu ném dưới đất (I) | **Bị cướp trong 20 tick lấy đà trên sàn** | — |
| Siêu ném / siêu úp trên không (W rồi I) | Không chặn được; chỉ cướp trên không được trước khi bấm I | Phải nhảy trước, nên lộ ý đồ |

**Số liệu**
- Chặn úp rổ: 8 tick cuối của cú lướt 16 tick; bóng bị đập về điểm cách vành 80 px phía trong sân; người úp không chạm bóng 36 tick; +30.
- Cướp trên không: tầm 30 px từ ngực tới tay; mỗi cú nhảy một lần; +25.
- Cướp hụt: hớ 18 tick (có sao choáng), event `whiff`.
- Đâm đổ: choáng 40 tick; +20.
- Bắt bài: tầm 70 px; khựng thêm 14 tick; người giả ném +10.
- Siêu úp và siêu ném trên không: năng lượng về 0.

**View**
- Chữ: CHẶN ÚP RỔ!, CƯỚP TRÊN KHÔNG!, ĐÂM ĐỔ!, BẮT BÀI!, SIÊU ÚP!.
- Pha counter khựng hình 6 tick và rung 2,5 px.
- Âm thanh: chặn hoặc đâm đổ kèm "ồ"; cướp trên không kèm tiếng reo.

**AI**
- Nhảy theo người cầm bóng đang bay, vung tay theo `air_steal_rate` (Dễ 0,2, Vừa 0,5, Khó 0,8).
- Nhảy chặn khi thấy úp rổ.
- Không lướt vào người đang thế thủ.
- Đầy năng lượng thì có thể siêu úp hoặc siêu ném trên không.

**Đo 6 trận AI đấu AI mỗi cấp (18/11)**

| Cấp | Cú ném | Bàn | Chặn | Chặn úp | Cướp | Hớ | Cướp trên không | Bắt bài | Siêu ném |
|---|---|---|---|---|---|---|---|---|---|
| Dễ | 62 | 47 | 1 | 1 | 21 | 19 | 3 | 0 | 24 |
| Vừa | 91 | 91 | 5 | 0 | 41 | 34 | 18 | 4 | 45 |
| Khó | 97 | 107 | 5 | 0 | 61 | 31 | 35 | 1 | 50 |

**Còn mở (cân bằng)**
- Siêu ném nhiều hơn hẳn (khoảng 8 lần mỗi trận ở mức Vừa và Khó) vì thưởng năng lượng lớn; có thể giảm thưởng hoặc tăng `energy_max`.
- AI hiếm khi chặn úp rổ (thời gian phản ứng lớn hơn cửa sổ 8 tick).
- AI không bao giờ đâm vào thế thủ (đúng thiết kế); người chơi thì có thể đâm vào.

**Chơi thử Cổng T-4**
1. AI úp rổ: nhảy dưới rổ đúng lúc → CHẶN ÚP RỔ!.
2. AI nhảy ném: nhảy theo rồi bấm J → CƯỚP TRÊN KHÔNG!.
3. Cướp ở xa: thấy sao choáng (hớ).
4. Đứng S trước AI lướt tới → ĐÂM ĐỔ! (AI ít khi lướt vào; tự thử bằng 2 cửa sổ online).
5. Giả ném cho AI nhảy → BẮT BÀI!, rồi ném lúc AI khựng.
6. W rồi I khi đầy năng lượng: xa rổ siêu ném, sát rổ siêu úp.

### T.12 Học chơi: hướng dẫn tương tác (G8T-5, PD-065, 18/11)
**Vì sao:** Đối kháng có hơn 10 động tác và 4 cách khắc chế, nhưng trang Cách chơi chỉ có chữ. Video thì người chơi chỉ xem, phải quay lại mỗi lần đổi luật, nặng bản Web và không biết người chơi đã hiểu chưa. Học chơi dạy bằng cách tự làm.

**Nguyên tắc**
1. Mỗi bài một động tác, một câu hướng dẫn kèm phím.
2. Xem mẫu, tự làm, nhận dấu tích.
3. Làm sai thì không phạt: tình huống tự dàn lại; trượt 3 lần thì hiện mẹo.
4. Bỏ qua được mọi lúc; học lại theo chương.
5. Mỗi bài 15–40 giây.

**Nội dung** (`data/minigames/basketball/tutorial_course.tres`; chữ và số chỉnh trong file này)

| Chương | Bài | Đối thủ (`TutorBot`) | Mục tiêu |
|---|---|---|---|
| 1 Cơ bản | Chạy và lướt · Ném bằng thanh lực · Ném 3 điểm · Ném trên không · Úp rổ | đứng yên | lướt 2 lần · ghi 2 bàn · 1 bàn 3 điểm · 1 bàn trên không · 1 lần úp rổ |
| 2 Phòng thủ | Cướp bóng · Chặn ném · Thế thủ | dẫn bóng tại chỗ rồi lên rổ · ném một cú · đi tới rồi lướt qua | cướp · chặn · đỡ cú lướt |
| 3 Khắc chế & Siêu | Chặn úp rổ · Cướp trên không · Giả ném bắt bài · Siêu ném | lao vào úp · nhảy giữ bóng · đứng chắn và nhảy theo · đứng yên | chặn úp rổ · cướp trên không · bắt bài · 1 bàn Siêu ném |

**Trong bài**
- Bảng trên sân: Chương · Bài, tên bài, nhãn XEM MẪU hoặc ĐẾN LƯỢT BẠN, phím (sáng khi đang bấm, kể cả lúc máy làm mẫu), câu hướng dẫn, tiến độ ("Ghi 2 bàn: 1/2") và mẹo.
- Đồng hồ ghi "Học chơi".
- Đạt mục tiêu: dấu tích kèm lời khen và tiếng "hoàn hảo", rồi sang bài sau.
- Trượt: chữ Thử lại!, sau đó tình huống dàn lại.
- Một lần thử bị tính là trượt khi đối thủ ghi điểm, mình ghi bàn không đúng yêu cầu, mất bóng, bóng rơi tự do (ném trượt, bị chặn, úp hụt) hoặc hết giờ của bài.
- Esc mở menu: Tiếp tục · Xem mẫu lại · Bỏ qua bài · Chọn chương · Thoát. Enter bỏ qua phần mẫu.
- Hết chương: thẻ "Xong chương" với Chương tiếp · Vào trận · Chọn chương.

**Vào Học chơi**
- Thẻ Học chơi ở Kiểu đấu và nút Học chơi ở Cách chơi.
- Lần đầu mở Kiểu đấu, một thẻ hỏi "Lần đầu chơi Đối kháng?" (Học chơi / Để sau). Thẻ chỉ hiện một lần.
- Màn chọn chương có dấu "Đã xong".
- Thông tin đã hỏi và các chương đã xong lưu trên máy (`LocalSettings` mục `basketball`: `tutorial_offered`, `tutorial_chapters`).

**Kỹ thuật**
- `TutorialLesson`, `TutorialCourse` (dữ liệu); `TutorialRules` (chấm, thuần); `TutorBot` (bot kịch bản, cùng giao diện với `LocalInput`, dùng cho cả đối thủ lẫn phần mẫu).
- `MatchSim.stage_drill()` chỉ dùng offline.
- `VersusScreen.start_tutorial()` và tín hiệu `stepped`; `VersusTutorial` (màn bài học); `VersusTutorialMenu` (chọn chương).
- `tutorial_test.gd` kiểm tra rằng phần mẫu của từng bài tự vượt qua bài đó với 3 seed, nên khi đổi luật mà bài không còn làm được thì test báo.

**Chơi thử Cổng T-5**
1. Xóa `[basketball]` trong `settings.cfg` (hoặc dùng máy mới), mở Đối kháng: thấy thẻ hỏi lần đầu.
2. Học chơi → Chương 1: mỗi bài có phần mẫu, rồi tự làm và nhận dấu tích.
3. Cố tình làm sai 3 lần: thấy Thử lại!, tình huống dàn lại, mẹo hiện ra.
4. Esc → Xem mẫu lại, Bỏ qua bài, Thoát.
5. Xong chương: thẻ Xong chương; ở màn chọn chương có Đã xong. Mở lại Đối kháng: không hỏi nữa.

**Còn mở**
- Chưa có frame Figma cho bảng bài học, màn chọn chương và thẻ hỏi lần đầu (dùng bộ UI gỗ có sẵn).
- Chưa có bản Android (phím cảm ứng chưa có).

## S. Âm thanh, kiểu cầu thủ, Đang nóng, Vật phẩm (G8S, đề xuất 17/11/2026)

> **Trạng thái: ĐÃ DUYỆT (PD-060 Accepted, Cổng S0, 17/11/2026).** S1 đã làm, chờ Cổng S1.
> Mục này bổ sung mục R (PD-059) và chỉ áp dụng cho Đối kháng. Ném bóng không đổi. Branch `feat/g8s-versus-hype` (tách từ `feat/g8r-side-view`).

### S.1 Vì sao làm
Chủ dự án thấy trận đối kháng "còn xơ xài". Bản G8R đã đủ hành động cơ bản: chạy, nhảy/chặn, ném theo thanh lực, giả ném, cướp, lướt, úp rổ, Siêu ném. Nhưng trận còn thiếu ba thứ:
1. **Không có âm thanh nào.** Bóng rổ chưa phát tiếng gì; chỉ piano có âm thanh.
2. **Hai bên giống hệt nhau.** Cùng chỉ số, cùng một Siêu ném, nên không có gì để chọn trước trận và không có lối chơi riêng.
3. **Không có khoảnh khắc lật kèo giữa trận** ngoài Siêu ném.

### S.2 Tham khảo và bằng chứng
| Nguồn | Đã xem gì | Ghi chú |
|---|---|---|
| Bản re-host "BasketballStars" trên GitHub (thực chất là *Basketball Legends 2019* của MadPuffers) | Audit tĩnh và chạy thử trong Docker không có mạng ngày 17/11 (báo cáo nằm **ngoài repo này**, trong thư mục audit riêng của chủ dự án). Chỉ quan sát màn chơi. | Repo không có giấy phép; bên re-host đã sửa credit và site-lock; dùng chân dung cầu thủ và logo NBA thật. **Không dùng bất kỳ code, số liệu, hình, âm thanh, tên hay danh sách kỹ năng nào.** |
| Quan sát khi chạy thử | Mỗi nhân vật có một kỹ năng và vài chỉ số khác nhau. Có ô power-up kích hoạt bằng phím. Bóng có vệt lửa. Tiếng khán giả, lưới, còi. Có bảng thành tích (3 điểm, úp rổ, chặn, cướp). | Chỉ rút ra **nguyên tắc thể loại**: bản sắc nhân vật, phần thưởng cho chuỗi, âm thanh phản hồi từng pha. |

### S.3 Học gì, làm khác gì
| Học (nguyên tắc) | Uiters làm thế nào |
|---|---|
| Âm thanh phản hồi mọi pha | Bộ âm **tự tổng hợp bằng script** (`tools/audio/make_bb_sfx.py`, giống cách làm mẫu piano), phát qua bus SFX/Music sẵn có. Không dùng âm thanh của game khác. |
| Nhân vật có bản sắc | 4 **kiểu cầu thủ** theo đời sinh viên UIT. Ngoại hình vẫn là nhân vật của người chơi (paperdoll); kiểu chỉ đổi chỉ số và kỹ năng. Không có người thật, đội thật hay logo. |
| Kỹ năng khi đầy năng lượng | Siêu ném (I) thành **kỹ năng theo kiểu**; cùng phím, cùng thanh năng lượng. |
| Thưởng cho chuỗi ghi điểm | **Đang nóng** sau 3 lần ghi liên tiếp, và đối thủ có cách "dập lửa". |
| Vật phẩm giữa trận | **Vật phẩm trên sân** mang chủ đề sinh viên, nhặt bằng cách chạy qua. **Không thêm phím** (PD-046), khác với cách bấm phím riêng của game tham khảo. |

### S.4 Luật bổ sung (số khởi đầu; cân bằng ở S4)
**Kiểu cầu thủ** (`Archetype` Resource, `data/minigames/basketball/archetypes/*.tres`)
- Chọn trước trận. **Cân bằng** là kiểu mặc định, giữ đúng thông số G8R.

| Kiểu | Thế mạnh | Kỹ năng (I, khi đầy năng lượng) |
|---|---|---|
| **Xạ thủ** (dân thuật toán) | Vùng xanh +1 tick; sai số theo khoảng cách ×0,6 | **Ném chuẩn**: như Siêu ném G8R (không sai số, không bị chặn) |
| **Phi công** (CLB thể thao) | Nhảy ×1,08; tầm úp rổ ×1,4 | **Úp rổ bay**: lao tới úp từ tối đa 200 px, không bị chặn |
| **Bức tường** (lớp trưởng) | Tầm chặn +10; tầm cướp ×1,2 | **Khoá chặt**, 4 giây: đối thủ trong 90 px chạy chậm ×0,7 và vùng xanh ×0,5 |
| **Tia chớp** (đi học muộn) | Chạy ×1,1; hồi lướt ×0,7 | **Bứt tốc**, 3 giây: chạy ×1,35, cướp hụt không bị khựng |

**Đang nóng**
- Ghi điểm liên tiếp mà đối thủ không ghi xen vào: từ lần thứ 3 trở đi là **ĐANG NÓNG**.
- Hiệu lực: vùng xanh +2 tick, năng lượng nhận ×1,5, bóng có vệt lửa.
- Mất trạng thái khi ném trượt hoặc khi đối thủ ghi điểm.
- Đối thủ **chặn** hoặc **cướp** được người đang nóng thì **dập lửa**: được +25 năng lượng.

**Vật phẩm**
- Mỗi lúc tối đa 1 vật phẩm trên sân. Cứ khoảng 15 giây đồng hồ trận lại sinh một vật phẩm, ở một trong 3 điểm cố định (chọn bằng `sim.rng`), tồn tại 8 giây.
- Nhặt khi đứng dưới sàn và |Δx| < 14.

| Vật phẩm | Tác dụng |
|---|---|
| **Cà phê sữa đá** | Chạy ×1,3 trong 5 giây |
| **Vở ghi chép** | Cú ném kế tiếp có vùng xanh ×2 |
| **Sạc dự phòng** | +40 năng lượng |

- Bật/tắt bằng `powerups_enabled` trong `match.tres`. Offline có lựa chọn ở "Kiểu đấu"; online mặc định bật.

**Tất định** (PD-055 không đổi)
- Mọi thứ ngẫu nhiên đi qua `sim.rng`.
- Kiểu, chuỗi, buff và vật phẩm nằm trong `snapshot()`/`restore()`; tăng phiên bản snapshot.
- Âm thanh, slow-motion và chữ bình luận chỉ ở phần nhìn.

### S.5 Âm thanh và cảm giác (chỉ phần nhìn)
**Âm thanh**
- Đập bóng, lưới, vành, bảng rổ, úp rổ, chặn, cướp, lướt.
- Tick thanh lực và "ding" khi thả trong vùng xanh/hoàn hảo; nạp kỹ năng, phát kỹ năng, nhặt vật phẩm.
- Còi, 3-2-1, còi hết giờ.
- Khán giả: nền loop, "ồ", reo. Khán giả to dần khi còn dưới 10 giây hoặc cách biệt từ 1 điểm trở xuống.
- Nhạc nền chiptune ngắn (loop).

**Event mới từ sim** (chỉ `emit`, không đổi trạng thái): `rim`, `board`, `bounce`, `perfect`, `buzzer`.

**Cảm giác**
- Slow-motion phần nhìn cho cú ném quyết định cuối trận; chỉ offline.
- Đóng băng khung hình khi úp rổ; nháy thanh lực khi ném hoàn hảo; rung bảng điểm khi ghi điểm.
- Chữ bình luận: HOÀN HẢO!, NÉM XA!, PHÁ BĨNH!, SÁT GIỜ!, ĐANG NÓNG!, DẬP LỬA!

**Đã làm ở S1 (17/11)** — kiến trúc ở [ARCHITECTURE.md](ARCHITECTURE.md) "Âm thanh và khoảnh khắc lớn"; test `versus_audio_test`.
- 18 âm tự tổng hợp, `versus_sounds.tres`, `VersusAudio`. Khán giả "căng" khi còn ≤ 10 giây, hoặc cách biệt ≤ 1 điểm sau lần giao bóng đầu.
- **Khác đề xuất:**
  - Sim chỉ thêm `rim`, `board`, `bounce`. "Hoàn hảo" lấy từ event `shot` có chất lượng 100. "Sát giờ" lấy từ `ticks_left = 0` lúc ghi điểm. Không cần thêm event `perfect` hay `buzzer`.
  - Thanh lực không kêu tick theo từng nhịp. Chỉ có **một tiếng chuông** khi vào vùng xanh, vừa làm cảm giác vừa là gợi ý canh lúc thả.
  - Bảng điểm **nháy viền** số của bên ghi thay vì rung, vì HUD đứng yên theo R.10.
  - Bỏ NÉM XA! và PHÁ BĨNH! để không chồng lên "+3" và "CƯỚP!" đã chốt theo Figma.
  - ĐANG NÓNG!, DẬP LỬA!, âm phát kỹ năng và âm nhặt vật phẩm thuộc S2/S3.
- **Slow-motion:** chỉ offline. Áp dụng khi cú ném đang bay, đồng hồ còn ≤ 90 tick, và bên ném đang hoà hoặc kém tối đa bằng số điểm của cú ném. Khi đó màn đấu chỉ bước sim 1 lần mỗi 3 khung hình.
- **Úp rổ:** khung hình đứng 6 tick, cộng với rung có sẵn.
- **HOÀN HẢO!** (chữ, âm hai nốt, thanh lực sáng) chỉ dành cho cú ném của người chơi; người đứng xem thì thấy của cả hai bên. Lý do: AI mức Khó thả trong vùng xanh gần như mọi cú, hiện cho AI thì chữ này mất giá trị.

**Chơi thử Cổng S1** (`godot --path game`, đăng nhập, ra sân sau Tòa C → Chơi Đối kháng → Vừa):
1. Đếm 3-2-1 có ba tiếng bíp, "Bắt đầu!" có tiếng còi; nghe được khán giả và nhạc. Kéo thanh Music/SFX trong Cài đặt thì to nhỏ theo.
2. Dẫn bóng (A/D): tiếng đập khớp lúc bóng chạm sàn.
3. Giữ J: chuông kêu đúng lúc con trỏ vào vùng xanh. Thả ngay lúc đó: "HOÀN HẢO!", tiếng hai nốt, thanh lực sáng lên.
4. Ném trượt: tiếng vành và bảng rổ, bóng nảy. Ghi điểm: lưới, khán giả reo, số điểm nháy. Úp rổ: tiếng rầm, khung hình khựng.
5. Chặn (W lúc đối thủ ném): tiếng chặn và "ồ". Cướp (K), lướt (Shift), Siêu ném (I) đều có tiếng riêng.
6. Esc: khán giả và nhạc dừng; tiếp tục thì chạy lại.
7. Còn dưới 10 giây: khán giả to lên. Ném lúc còn ~1 giây khi đang hoà hoặc kém: bóng bay chậm lại. Vào trong lúc hết giờ: "SÁT GIỜ!", sau đó còi hết giờ.

### S.6 Điều khiển
Không đổi phím (PD-046, PD-059). I vẫn là kỹ năng; vật phẩm nhặt bằng cách chạy qua.

### S.7 Art
- Chỉ thêm hình **vẽ bằng code** cỡ nhỏ theo cách `versus_art.gd`/`side_fx.gd`: icon kiểu cầu thủ, vật phẩm 12 px, icon buff.
- Phụ kiện riêng cho từng kiểu (băng đô, kính…) cần chủ dự án yêu cầu rõ, và sẽ đi qua một cổng art riêng.

### S.8 Lộ trình và cổng
| Bước | Nội dung | Cổng |
|---|---|---|
| S0 | Mục S này, PD-060 (Proposed) | **Cổng S0:** chủ dự án duyệt PD-060 |
| S1 | Âm thanh và cảm giác (chỉ phần nhìn). **Đã làm 17/11**, chờ chơi thử | **Cổng S1:** chơi thử với AI |
| S2 | Kiểu cầu thủ: lõi, AI, màn chọn kiểu, HUD, Cách chơi | **Cổng S2:** chơi thử 4 kiểu |
| S3 | Đang nóng và Vật phẩm | **Cổng S3:** chơi thử |
| S4 | Cân bằng (500 trận AI đấu AI, mỗi cặp kiểu thắng 40–60 %), chọn kiểu trong lobby online, cập nhật docs | **Cổng S4:** chơi thử offline và online |

---

## R. Thiết kế lại nhìn ngang (G8R, 17/11/2026)

> **Mục này thay mục 0 (dòng 2, 3, 6, 7, 8), mục 3 và mục 4.1, 4.5 cho chế độ Đối kháng.** Quyết định: PD-059. Ném bóng không đổi.
> Các mục cũ giữ lại làm lịch sử của bản top-down (G8, G9).

### R.1 Vì sao làm lại
Bản G8/G9 nhìn từ trên xuống 3/4, cả sân, 1v1 và 2v2, chạm 11:
- Nhân vật 16×32 trên sân rộng hơn màn hình rất khó đọc động tác: ném, chặn, cướp trông gần giống nhau.
- Độ cao khi nhảy phải đoán qua bóng đổ, nên chặn và úp rổ khó canh.
- Camera trượt làm mất nửa sân, người chơi không thấy rổ mình.
- HUD đang là bản dựng lại mockup Figma, chưa có cảm giác arcade.

Chủ dự án muốn chơi theo lối Basketball Stars: nhìn ngang, 1v1, trận ngắn, nhịp nhanh.

### R.2 Tham khảo và bằng chứng
| Nguồn | Đã xem gì | Ghi chú |
|---|---|---|
| y8.com/games/basketball_stars | Mở bằng **REA** (`capture_browser_scenario`, Chromium 157, evidence `ev_7162a394…`) và bằng trình duyệt trong app ngày 17/11. Đọc phần mô tả của nhà phát hành; xem ảnh thu nhỏ màn đấu. | Game không chạy trong khung nhúng của trình duyệt kiểm thử (cần quảng cáo / tài khoản), nên **chưa đo được trong trận**. Không đọc bundle, không trích hằng số hay asset. |
| Mô tả của nhà phát hành (y8) | Giả ném để mở khoảng trống, cướp đúng lúc, nhảy chặn, úp rổ; siêu ném có thể lật tỉ số; trận nhanh, giải đấu tăng dần độ khó; hai người cùng máy; thắng khi nhiều điểm hơn lúc hết giờ. | Tóm tắt, không chép nguyên văn. |
| Ảnh thu nhỏ màn đấu (y8) | Nhìn ngang, rổ ở hai mép màn, bảng điểm ở giữa trên có đồng hồ, bóng siêu ném có vệt lửa, nhân vật đầu to. | Chỉ quan sát bố cục. |
| **Hoop Rivals** (bản web của chủ dự án, `outputs/hoop-rivals`) | Chạy cục bộ và đấu với máy; đọc `core.js`, `render.js`, `ANALYSIS.md`, 11 test. | Mã của chủ dự án, nên dùng được làm số khởi đầu. Bố cục: bảng điểm giữa trên, cả sân trong một màn, rổ sát mép, hai thanh "Super shot" ở góc dưới, thanh lực trên đầu người ném. |
| Ghi chú cũ (mục 1) | CrazyGames / Poki: trận 1 phút, ném và cướp chung phím, chặn và giả ném chung phím, super shot. | Mục 1.3 "chưa xác minh góc nhìn ngang": ảnh y8 cho thấy nhìn ngang. |

### R.3 Học gì, làm khác gì
| Học (lối chơi) | Uiters làm thế nào |
|---|---|
| Nhìn ngang, cả sân trong một màn, hai rổ ở hai mép | Sân ngoài trời **sau tòa C** nhìn ngang: tòa C, hàng cây, hàng rào phía sau (vẽ theo ảnh sân thật như Ném bóng). Camera đứng yên. |
| Nhân vật đầu to để đọc nét mặt và động tác | **Pixel chibi 32×48**, đầu khoảng 20 px. Màu da, tóc, kiểu tóc là **nhân vật của người chơi** (shader đổi màu của paperdoll); áo theo đội Đỏ / Xanh lá. Không giống nhân vật của hai game tham khảo. |
| Trận ngắn có đồng hồ | **60 giây**; hòa thì **hiệp phụ 15 giây**, lặp lại. Áp dụng cả offline và online. |
| Ném giữ rồi thả theo thanh lực | Giữ **J**: thanh lực trên đầu, thả trong vùng xanh. Bị kèm sát thì vùng xanh hẹp lại (giữ `ShotModel`). Ném vào hay không vẫn là vật lý bóng thật (`BallSim`). |
| Giả ném, cướp, nhảy chặn, úp rổ | Như cũ, nhưng theo một trục: cướp xét khoảng cách ngang và hướng mặt; chặn xét tay tới bóng trên mặt phẳng ngang–cao. |
| Siêu ném khi đầy năng lượng | **Siêu ném (I)**: năng lượng đầy thì ném không có sai số, bóng có vệt lửa pixel. Năng lượng lên theo thời gian và theo pha hay. |
| Hai người cùng máy, giải đấu | **Không làm** (chủ dự án chọn 17/11). Đối kháng người–người là **Bạn bè 1v1 online** có Elo. |
| 2v2 (có ở bản gốc) | **Bỏ**: sân nhìn ngang 4 người trên một đường sàn quá chật. |

Không dùng tên, nhân vật, hình, âm thanh hay bố cục màn của Basketball Stars. Hoop Rivals chỉ dùng phần lõi luật và số liệu, không dùng phong cách vector neon (lệch style guide pixel).

### R.4 Luật trận
> **Thay bởi T.5 (G8T, PD-061)** cho ném, úp rổ, chặn, cướp và giao bóng; đồng hồ, điểm và năng lượng giữ nguyên.

- 1v1, mỗi người tấn công rổ của đối thủ. Đỏ (ghế 0) tấn công rổ phải.
- Trận **60 giây**. Hết giờ, ai nhiều điểm hơn thắng; hòa thì **hiệp phụ 15 giây**, lặp lại tới khi có người thắng.
- **2 điểm** trong vạch, **3 điểm** ngoài vạch (cách vành `three_point_distance` theo chiều ngang). Úp rổ 2 điểm. Siêu ném tính theo vạch như ném thường.
- Ghi điểm thì người kia giao bóng ở giữa sân sau một nhịp ngắn.
- **Năng lượng** 0–100: +3,5 mỗi giây, ném +8, cướp +15, chặn +18, ghi điểm +18. Đầy thì có Siêu ném; Siêu ném dùng hết năng lượng và không bị chặn, cả lúc lấy đà lẫn lúc bóng bay (chủ dự án chốt 17/11).
- Không phạm lỗi, không luật 24 giây, không ném phạt.
- Bóng rơi tự do thì ai chạm trước người đó cầm.
- Trận với NPC không tính Elo. Bạn bè 1v1 online tính Elo (PD-055 giữ nguyên). Rời trận tính thua.

### R.5 Điều khiển (PC; chỉ chạy trong mode MINIGAME)
> **Thay bởi T.4 (G8T, PD-061).**

| Phím | Hành động | Cơ chế |
|---|---|---|
| A / D, ← / → | Chạy | Cầm bóng thì tự dẫn bóng, chậm hơn một chút |
| W, ↑, Space, L | Nhảy / chặn | Nhảy cao cố định; ở trên không gần bóng vừa ném là chặn. Cầm bóng mà nhảy sát rổ đối phương là **úp rổ** |
| J | Ném / giả ném | Giữ để lấy đà (thanh lực), thả trong vùng xanh; chạm nhanh là giả ném |
| K | Cướp | Với tay phía trước; trúng khi người cầm bóng ở gần và không đang lấy đà; hụt thì khựng ngắn |
| Shift | Lướt | Bứt tốc ngắn, có hồi chiêu |
| I | Siêu ném | Chỉ khi năng lượng đầy |
| Esc | Tạm dừng | Trận online vẫn chạy |

Action mới `bb_jump` (thay `bb_block`) và `bb_super` (thay `bb_pass`); không thêm phím vật lý mới (PD-046 bổ sung).

### R.6 Màn hình (640×360, Figma v2)
- Màn đấu: bảng tỉ số gỗ ở giữa trên, gồm Đỏ, điểm, đồng hồ "0:42" hoặc "Hiệp phụ", điểm, Xanh lá. Tên người chơi trên đầu.
- Thanh lực trên đầu người đang ném. Hai thanh **Siêu ném** ở góc dưới trái/phải, đầy thì sáng.
- Chữ nổi: CHẶN!, CƯỚP!, ÚP RỔ!, SIÊU NÉM!, +2 / +3, HIỆP PHỤ!
- Đếm 3-2-1 lúc giao bóng đầu. Gợi ý phím ở dưới. Chip "Online · 62 ms" khi đấu online.
- Các màn menu giữ khung gỗ và component Figma cũ, chỉ đổi nội dung:
  - Chọn kiểu đấu: 2 thẻ.
  - Độ khó: luật mới.
  - Phòng chờ 1v1: 2 ghế.
  - Cách chơi: phím mới.
  - Kết quả: thêm Siêu ném, Úp rổ.

### R.7 Kiến trúc (giữ / sửa / viết lại)
Khảo sát module ngày 17/11 cho thấy lõi ít phụ thuộc góc nhìn: vị trí là `(x, y)` mặt sân cộng độ cao `z`, nên đặt `y ≡ 0` là có mặt phẳng nhìn ngang.

- **Giữ nguyên:**
  - `BallSim`, `ShotSolver`, `CourtFrame`, `ShotModel`;
  - `NetMatch`, `ServerMatches`, `EloRules`, `AccountStore`;
  - `VersusWiring`, `BasketballWiring`, `CourtMenu`, `VersusArt`;
  - màn tạm dừng, kết quả, phòng chờ (chỉ đổi chữ).
- **Sửa:**
  - `MatchRules`: đồng hồ 60 giây, hiệp phụ.
  - `MatchParams` / `match.tres`, `AthleteState` (năng lượng).
  - `Intent` (bit nhảy, siêu ném), `LocalInput` (chỉ trục ngang), `AIParams`.
  - `ServerMatch` (1v1), `MatchClient` (nội suy cả `z`).
- **Viết lại:**
  - phần hành động của `MatchSim`, giữ đúng bề mặt mà tầng mạng gọi: `step`, `snapshot`/`restore`, `history_at`, `step_movement`, `hand_of`, `ball_world`;
  - `BasketballAI`;
  - màn đấu `VersusScreen`, `AthleteView`, bóng; `SideCourt` thay `VersusCourt` và `VersusHoop`.
- Tham số bóng riêng `versus_ball.tres` (vành thấp hợp nhân vật chibi); Ném bóng không đổi.

### R.8 Art (vẽ bằng script, chủ dự án yêu cầu 17/11)
- `game/art_source/char_athlete_v02/make_athlete_chibi.py`:
  - khung 32×48, hướng phải, game lật gương;
  - lớp thân, 6 kiểu tóc, áo hai đội;
  - đứng, chạy, dẫn bóng, nhảy, lấy đà, ném, giả ném, úp rổ, cướp, chặn, lướt, siêu ném, choáng, ăn mừng.
- `game/art_source/bb_side_court_v01/make_side_court.py`:
  - nền 640×360 (tòa C, cây, hàng rào, mặt sân và vạch nhìn nghiêng);
  - trụ rổ khung lưới tách lớp trước/sau;
  - vệt siêu ném, hiệu ứng ghi điểm.
- Dùng lại bóng, bóng đổ và bụi của bản cũ. Asset top-down giữ trong repo.

#### R.8b Làm lại art v02 (Cổng R1 chưa đạt, 17/11)
Bản vẽ bằng script ở trên chưa đạt. Chủ dự án nhận xét:
- **Nhân vật:** đầu và mắt chưa ổn, thân ngắn, tay chân nhỏ, tư thế nghiêng hẳn sang ngang không hợp góc nhìn sân.
- **Động tác:** nhiều động tác giống nhau, thiếu chuyển trọng tâm.
- **Bóng:** nhỏ, ở thấp khi ném.
- **Rổ:** vành thấp, khó nhận ra.
- **Tỉ lệ:** nhân vật nhỏ so với sân.
- **Phong cách:** nhân vật đơn giản so với nền nhiều chi tiết.

Đã chốt (chủ dự án chọn):
- **Cách vẽ:**
  - Ban đầu thử tạo ảnh bằng Codex CLI. Chủ dự án thấy 3 ảnh mẫu không đồng bộ với art của game nên bỏ cách này; không ảnh Codex nào vào repo.
  - Cách chốt: vẽ bằng code theo khung xương, ghép từ các bộ phận pixel vẽ tay. Chỉ dùng bảng màu `upl_core_v1` / `upl_avatar_v1`, viền `#222034`, kiểu mặt là bản lớn của paperdoll trên campus.
  - Sau đó chỉnh tay trong Pixelorama; file `.pxo` là bản gốc sản xuất.
- **Cỡ:** khung 64×96, người cao khoảng 88 px, nhìn 3/4 (thấy ngực, số áo và hai mắt). Camera vẫn đứng yên, thấy cả sân.
- **Bố cục** (`side_court_v02.json`):

  | Thông số | Giá trị |
  |---|---|
  | Sàn | y ≈ 316 |
  | Tâm vành | x 58 / 582, cao hơn sàn 150 px |
  | Vành | rộng 30 px |
  | Vạch 3 điểm | 190 px |
  | Bóng | 16 px |

- **Động tác:** mỗi động tác có lấy đà và theo đà. Đứng 4, chạy 6, dẫn bóng 6, nhảy 4, ném 4, giả ném 3, úp rổ 4, cướp 3, chặn 3, lướt 3, siêu ném 4, choáng 2, ăn mừng 4 khung.
- **Nền:** tòa nhà và cây nhỏ hơn, nhạt hơn để nhân vật nổi. Mặt sân giữ xanh lá.
- **Thư mục:** nguồn ở `game/art_source/bb_side_v02/`, bản dùng trong game ở `game/assets/minigames/basketball/side_v02/`. Art v01 giữ trong repo.

### R.9 Lộ trình và cổng
| Bước | Nội dung | Cổng |
|---|---|---|
| R0 | Phân tích (mục này), PD-059 | |
| R1 | Art bằng script (v01 không đạt) → art v02 vẽ bằng code + Pixelorama | **Cổng R1b:** đã duyệt 17/11 |
| R2 | Figma frame v2, đánh dấu frame cũ | **Cổng R1:** duyệt phân tích, art, Figma |
| R3 | Lõi, AI, màn đấu, menu (offline) | |
| R4 | Online 1v1, Elo | **Cổng R2:** chơi thử NPC và hai cửa sổ, đã duyệt 17/11 |

### R.10 Màn đấu nhìn ngang với art v02 (17/11)
- **Chiếu lên màn:** điểm `(x, z)` của trận vẽ ở `(x, floor_y − z)`, `floor_y` = 316 lấy từ `side_court_v02.json`. Camera đứng yên. `side_view_test` kiểm tra vành, vạch 3 điểm và hai đầu sân của `match.tres` khớp với art.
- **Thứ tự vẽ** (`versus.tscn`):
  1. nền và nửa sau hai rổ (`SideCourt` BACK);
  2. bóng đổ (`SideShadows`);
  3. cầu thủ (`AthleteView`, xếp theo x);
  4. bóng (`VersusBall`);
  5. nửa trước vành và lưới (`SideCourt` FRONT), nên bóng rơi qua lưới thì đi sau vành;
  6. hiệu ứng (`SideFx`);
  7. HUD (`VersusHud`).
- **Dữ liệu art:** `VersusArt` đọc `side_court_v02.json` và `athlete_v02_frames.json`.
- **Cầu thủ:**
  - Ghép ba lớp thân → áo → tóc. Quay trái thì lật sprite và dùng tấm áo `left`.
  - Màu da và tóc đổi bằng đúng shader của paperdoll (`paperdoll_swap.gdshader`).
  - Cầu thủ của người chơi mặc `AvatarLook` của người chơi: shell đưa vào `VersusWiring.player_look`, wiring gán vào `VersusScreen.my_look`, không tra cứu toàn cục.
  - NPC và người chơi online khác nhận một look cố định theo ghế và tên (`VersusArt.look_for`), vì server chưa gửi look trong trận.
- **Tư thế → khung hình:** bảng `pose_anims` trong `versus_feel.tres`.
  - `shoot_charge` dùng khung 0–1 của `shoot`, đổi khung ở `fake_ticks`. `shoot` dùng khung 2–3.
  - Ném, giả ném, úp rổ, cướp, lướt, siêu ném chạy theo `action_tick` của sim. Khung với tay của cú cướp rơi đúng `steal_active_tick`.
  - Nhảy và chặn chạy theo `vz` (lấy đà, lên, xuống, tiếp đất).
  - Còn lại lặp theo fps của tấm sprite.
  - Bóng đang cầm vẽ ở điểm `hand` của khung (art quyết định chỗ vẽ, sim giữ điểm tay của luật). Khi dẫn bóng, bóng nảy từ tay xuống sàn hai lần mỗi vòng.
- **Cảm giác** (`VersusFeel`, `versus_feel.tres`; chỉ ở phần nhìn):
  - rung màn khi úp rổ và chặn;
  - hitstop 4–5 tick khi chặn và khi siêu ném rời tay (chỉ đứng hình phần vẽ sân);
  - lưới rung, bụi khi tiếp đất và khi lướt, vệt lửa, chấm quỹ đạo;
  - chữ nổi lên rồi rơi;
  - test chạy hai trận giống nhau, một trận bị rung và hitstop liên tục; snapshot của sim vẫn giống từng byte.
  - Cài đặt chưa có mục "giảm chuyển động", nên rung chưa tắt được.
- **HUD** theo Figma 112:173 (bản cuối):
  - Bảng tỉ số gỗ ở giữa trên, gồm chip đội có mặt 16×16 cắt từ khung đứng, điểm, đồng hồ "0:42" trên "Hiệp 1" / "Hiệp phụ".
  - Hai ô Siêu ném nền mực viền gỗ sát hai bên bảng, đáy thẳng hàng với bảng. Thanh đầy thì sáng viền; ô của người chơi khi đầy ghi "SIÊU NÉM sẵn sàng · I".
  - Thanh lực 28×5 nằm trên thẻ tên của người chơi. Hai thẻ tên gần nhau thì tách sang hai bên.
  - Chữ nổi: CHẶN!, CƯỚP!, ÚP RỔ!, SIÊU NÉM!, +2 / +3. Vẽ bằng font pixel đậm ở cỡ gốc, phóng nguyên lần (×2; số đếm ngược ×4), viền mực 8 hướng và bóng 1 px (`OutlineLabel.draw_chunky`). Chữ không lên cao hơn banner đang hiện.
  - Đếm 3-2-1 trong lần giao bóng đầu, rồi "Bắt đầu!"; "Hiệp phụ!" khi vào hiệp phụ; "Hết giờ!" khi hết trận.
  - Dải phím cao 24 px ở y 336–360 (mảnh viền mỏng của bộ UI gỗ), phím `compact` 15 px, cách đều; "Esc Tạm dừng" ở góc phải dưới.
  - Chip "Online · N ms" ở góc phải trên: ước lượng từ số Intent chưa được server xác nhận × 16,7 ms.
- **Khác Figma:**
  - Bảng tỉ số cao 40 px thay vì 36: font Uiters Pixel 16 px cần chỗ cho hai dòng giữa viền gỗ. Bảng vẫn nằm trong dải yên 0–44.
  - Đếm 3-2-1 nằm gọn trong 60 tick giao bóng của sim, mỗi số khoảng 0,33 giây. Muốn chậm hơn phải tăng `inbound_ticks`, tức là đổi luật.
- **Menu:** chữ theo Figma v2 (109:152, 109:287, 109:522, 109:642): bỏ 2v2, chuyền và L chặn; đội "XANH LÁ". Bảng kết quả đặt Bạn và đối thủ cạnh nhau, có thêm Úp rổ và Siêu ném. Nền các menu là sân v02 (`SideCourt` standalone) dưới lớp mực 45 % (55 % ở Kết quả và Tạm dừng).
- **Điều khiển cảm ứng:** chưa có. Tab Android trong Cách chơi vẫn khóa ("Sắp có"); frame 17 (112:294) để dành cho G11.
- **Chỉnh chặn bóng (chủ dự án yêu cầu sau Cổng R2, 17/11):** chặn khó hơn một chút.
  - `block_radius` 20 → 16: tay phải gần bóng hơn.
  - `block_window_ticks` 10 → 7: chỉ chặn được trong 7 tick đầu sau khi bóng rời tay.
  - Đo bằng 6 trận AI đấu AI ở mỗi mức, tính trên tổng số lần ném, úp rổ và Siêu ném:

    | Mức AI | Tỉ lệ bị chặn trước | Sau |
    |---|---|---|
    | Vừa | 31 % | 26 % |
    | Khó | 51 % | 45 % |
    | Dễ | 0 % | 0 % |
- **Siêu ném không bị chặn (chủ dự án yêu cầu, 17/11):** `_try_block` bỏ qua bóng Siêu ném đang bay (`shot_super`) và người đang lấy đà Siêu ném (`Action.SUPER`). `match_sim_test` kiểm tra cả hai thời điểm nhảy. Chữ trong Cách chơi giữ nguyên theo Figma 15 v2.

---

## 0. Quyết định đã duyệt (15/11)
| # | Hạng mục | Quyết định |
|---|---|---|
| 1 | Phạm vi | Làm **tất cả giai đoạn** P0–P5. Ước lượng tính theo **ngày** vì làm cùng agent |
| 2 | Sân, luật thắng | **Cả sân, 2 rổ**. Đội nào **chạm 11 điểm** trước thì thắng |
| 3 | Ném trong đối kháng | **Kiểu Basketball Stars**: giữ phím Ném để nhảy, thả đúng lúc theo vòng canh thời điểm |
| 4 | Ném bóng (chế độ cũ) | **Giữ kéo chuột** để ngắm |
| 5 | Tính điểm | **2 / 3 điểm**: trong vạch 2 điểm, ngoài vạch 3 điểm |
| 6 | Siêu cú, kỹ năng ngành | **Không** có cả hai |
| 7 | Bạn bè 1v1 | Trước hết là **online trong phòng**. Chưa làm 2 người cùng bàn phím |
| 8 | Phím PC | Giữ nguyên: **J** ném (giữ/thả; chạm nhanh là giả ném), **K** cướp, **L/Space** chặn, **Shift** lướt, **I** chuyền. Úp rổ = lướt + ném khi ở gần rổ. Không có phím U |
| 9 | Android | Xuất **APK** |
| 10 | BXH đối kháng | Điểm xếp hạng kiểu **Elo**. Đấu NPC không đổi Elo |
| 11 | NPC ở sân | **Không** đặt NPC luyện tập đứng sẵn |
| 12 | Audit, Figma | Đã audit (chỉ đọc) và đã vẽ Figma |
| 13 | Kiến trúc | **PD-044** mode `MINIGAME`, **PD-045** module `minigames/basketball/` + trận trong scene sân riêng, **PD-046** action `bb_*`: duyệt |
| 14 | Vị trí | **2 sân bóng rổ phía sau Tòa C** (chủ dự án xác nhận qua ảnh bản đồ game) |

---

## 1. Research: Basketball Stars (MadPuffers, 2019)

### 1.1 Lưu ý nhầm tên
Có hai game cùng tên:
- **Bản MadPuffers** (HTML5, CrazyGames/Poki): đối tượng nghiên cứu.
- **Bản Miniclip** (mobile): ném bằng vuốt, có PvP online thật. Các review trên Pocket Gamer, Gamezebo nói về bản này.

### 1.2 Thông tin đã xác minh (CrazyGames, Poki)
| Hạng mục | Nội dung |
|---|---|
| Phát hành | MadPuffers, 5/2019, HTML5, chạy trên web (desktop, mobile, tablet) |
| Chế độ | 1v1, 2v2; Quick Match, Tournament; chọn vai tấn công/phòng thủ; 3 kiểu chơi 2 người cùng máy |
| Thời lượng | Trận 1 phút |
| Điều khiển | WASD/mũi tên; ném và cướp chung 1 phím; giả ném và chặn chung 1 phím; lướt bằng bấm đúp hướng; super shot |
| Ném | Càng gần rổ càng khó bị chặn; ném vội dễ bị chặn hoặc cướp |
| Kỹ năng riêng | Mỗi cầu thủ một kỹ năng |

### 1.3 Chưa xác minh
Góc nhìn ngang và sân nửa (khả năng cao); có ném 3 điểm hay không (hai nguồn mâu thuẫn); cơ chế cướp và úp rổ chi tiết; AI; không có online thật (giả định).

### 1.4 Điều học được (chỉ nguyên tắc)
1. Ít phím, mỗi phím có nghĩa theo ngữ cảnh.
2. Trận ngắn, nhịp nhanh.
3. Rủi ro theo khoảng cách: ném xa dễ bị chặn, gần rổ khó bị chặn.
4. Đối kháng trực tiếp tạo khoảnh khắc xã hội. Với Uiters, chơi chung máy được thay bằng **online trong phòng**.

---

## 2. Audit repo (15/11)
> Gộp nguyên văn từ `basketball-versus-audit.md`. Đây là ảnh chụp repo tại `bddc79d` (VS7), trước PR #55; thiết kế bóng rổ của PR #55 nay ở [archive/basketball_v1/](archive/basketball_v1/GODOT_ARCHITECTURE.md).

> Chỉ đọc, không sửa file nào. Repo `elnino282/uiters_simulator`, nhánh `feat/chapter1-vs7`, commit `bddc79d` (VS7). Working tree: chỉ có các file skill Sprite Forge chưa track.
> Nguồn: `AGENTS.md`, `docs/PROJECT_STATUS.md`, `docs/PATTERN_DECISIONS.md`, `game/project.godot`, `game/scripts/**`, `game/data/campus/ground_v02_surfaces.json`, `docs/campus/*`.
> **Tối 15/11, chủ dự án đã chốt cả 3 câu hỏi ở mục 2.5.**

### 2.1 Kết luận nhanh
1. **Chưa có hệ thống ném bóng nào.** Không có code bóng rổ, minigame, vật lý bóng hay sân trong `game/scripts`, `game/scenes`, `game/data`. **P0 phải dựng lõi ném từ đầu** (`BallSim`, `ShotSolver`), dùng chung cho Ném bóng và Đối kháng.
2. **Chưa có code mạng.** Không có `MultiplayerPeer`, WebSocket hay `rpc`. Online phụ thuộc hạ tầng phòng chưa tồn tại.
3. **Repo đang là Chương 1 chơi một mình** (VS0–VS7). Chủ dự án đã quyết định **bỏ Chương 1**, game chỉ online (mục 2.5).
4. **Kiến trúc hợp với đề xuất.** `GameplayRoot` là mediator (156 dòng, giới hạn ~150) và nối từng hệ thống qua các file `*_wiring.gd` dạng RefCounted. Bóng rổ đi theo đúng mẫu này: `BasketballWiring` + `MatchSim` dạng RefCounted, không thêm autoload.

### 2.2 Hiện trạng chi tiết
| Hạng mục | Thực tế trong repo | Ảnh hưởng tới Đối kháng |
|---|---|---|
| Engine, hiển thị | Godot 4.7.2, Compatibility, viewport 640×360, ô 16×16 | Đúng như thiết kế |
| Autoload | Không có. PD-009 đã bị **PD-018** thay thế (giữ trạng thái không cần autoload) | Trích dẫn đúng là "không autoload (PD-018)" |
| Mediator | `GameplayRoot` + `album_wiring`, `chapter_wiring`, `guidance_wiring`, `save_wiring`, `stuck_wiring` | Thêm `BasketballWiring`; gỡ `chapter_wiring`, `save_wiring`, `stuck_wiring` khi bỏ Chương 1 sẽ giải phóng chỗ trong `GameplayRoot` |
| Chế độ chơi | `ModeController` (PD-033): `EXPLORE, DIALOGUE, MAP, PHOTO, MENU`; chỉ EXPLORE cho di chuyển, Pause đứng ngoài | Thêm mode **`MINIGAME`** (PD-044) |
| Player | `CharacterBody2D`, `move_speed = 120`, `set_controls_enabled`, `set_uniform` (đổi palette áo) | Không đụng tới. Làm `Athlete` riêng cho minigame |
| Phím | WASD/mũi tên, E tương tác, Esc pause, M bản đồ, Tab nhiệm vụ, **C chụp ảnh, J sổ tay, I túi đồ** | **Trùng phím:** J (Ném) và I (Chuyền). Dùng action riêng `bb_*` chỉ chạy trong mode MINIGAME (PD-046); các màn J/I/C bỏ qua phím khi mode khác EXPLORE |
| Tương tác | `Interactable`, `InteractionDetector`, `InteractionHintSensor`, `GateCheckpoint`, `ReadableSign` | Dùng `Interactable` làm điểm vào sân |
| Dữ liệu | Resource có kiểu, ID ổn định (`npc_*`, `quest_*`, `loc_*`, `item_*`) | Thêm `loc_basketball_court_1/2` và `.tres` tham số trận |
| Save | `SaveService` + `GameState.to_snapshot()` (PD-019), 1 slot | Gỡ khỏi luồng khi chuyển online; điểm và Elo lưu trên server |
| UI | Theme VT323 (`ui_theme.tres`), pause menu, toast, bag, journal | Font **Uiters Pixel chưa có trong repo**; bản sao ở `ref/uiters_online_handoff/fonts/` |
| Test | 45 bước Godot trong `.github/workflows/validate.yml`, kèm test Python | Mỗi logic mới cần suite GDScript và phải thêm vào CI trong cùng PR |
| Quy tắc art | Không tự sinh art nếu chưa được yêu cầu; đăng ký asset trong `docs/art/manifests/` | Greybox trước; animation paperdoll cần yêu cầu rõ ràng |

### 2.3 Sân bóng rổ trên bản đồ
- **Chủ dự án xác nhận 15/11: 2 sân bóng rổ nằm phía sau Tòa C** (ảnh chụp bản đồ game: hai mặt sân xanh dương trên bãi cỏ, sau dãy nhà dài của Tòa C).
- Ground v02 vẽ các mặt sân này từ các record `court_or_plaza_*` trong `game/data/campus/ground_v02_surfaces.json`. Bước G0 phải **tìm đúng 2 ID** bằng cách đối chiếu toạ độ với Tòa C, rồi ghi vào [`docs/CAMPUS_REFERENCE.md`](CAMPUS_REFERENCE.md) (xong ở G0).
- Theo `AGENTS.md`: không đổi layout campus. Đặt `Interactable` trong `main.tscn`, **không** đặt trong scene campus được sinh tự động.
- Trận đấu chạy trong **scene sân riêng** (PD-045), không mô phỏng trên chính map campus. Vạch sân và cột rổ trên bản đồ để đợt art sau.

### 2.4 Mức tái sử dụng thực tế
| Thành phần | Dùng lại | Ghi chú |
|---|---|---|
| `Interactable`, detector, prompt | Có | Điểm vào sân |
| `ModeController` | Có, thêm một mode | PD-044 |
| Mẫu `*_wiring.gd` | Có | `BasketballWiring` |
| Pause menu, toast, theme | Có | Màn kết quả và HUD trận là màn mới |
| `Player`, animation | Một phần | Chỉ dùng chung sprite/palette; Athlete là node mới |
| Lõi ném, vật lý bóng | **Không có** | Viết mới ở P0 (bước G6) |
| Mạng, phòng, BXH server | **Không có** | Bước G1–G3, G9 |

### 2.5 Quyết định của chủ dự án (15/11)
1. **Hướng sản phẩm:** **bỏ Chương 1 chơi một mình và chế độ chương**, tập trung online. Code dùng lại / gỡ: [ONLINE_PLAN.md](ONLINE_PLAN.md) mục 3.
2. **PD-044, PD-045, PD-046: duyệt.**
   - PD-044: `ModeController` thêm mode `MINIGAME`. Các overlay J, I, C, M bỏ qua phím khi mode khác EXPLORE.
   - PD-045: Minigame bóng rổ là module `minigames/basketball/` với lõi RefCounted chạy được headless (`BallSim`, `ShotSolver`, `MatchRules`, `MatchSim`), nối qua `BasketballWiring`. Trận chạy trong scene sân riêng.
   - PD-046: Action riêng cho minigame (`bb_*`) dùng chung phím vật lý J/K/L/Shift/I; chỉ hoạt động trong mode MINIGAME.
3. **Vị trí sân:** 2 sân phía sau Tòa C.

### 2.6 Ảnh hưởng tới lộ trình
- Lộ trình chung chuyển sang G0–G11 trong [ONLINE_PLAN.md](ONLINE_PLAN.md). Bóng rổ nằm ở G6 (Ném bóng), G8 (Đối kháng offline), G9 (Đối kháng online), G11 (APK).
- G6 cần điểm vào sân và khung minigame, không cần mạng cho phần lõi. Phần gửi điểm lên server cần G1–G3.

---

## 3. Gameplay

### 3.1 Chế độ ở sân
Đứng ở một trong 2 sân sau Tòa C, nhấn **E** → màn 11:
- **Ném bóng** (giữ nguyên): 60 giây, kéo chuột, BXH điểm. Mỗi rổ 1 người. Từ G6a có hai chế độ: **Arcade** (60 giây,
  đồng hồ chạy từ cú ném đầu) và **Luyện tập** (không giờ, tự chọn 1 trong 5 vị trí, quỹ đạo dự đoán cả đường).
  Góc nhìn ném kiểu Basketball FRVR (không thấy nhân vật): bóng ở giữa đáy màn hình, vuốt về phía rổ rồi thả (độ dài
  là lực, góc lệch là hướng), camera lướt sang vị trí kế sau mỗi cú; sân vẽ theo ảnh sân sau Tòa C.
  Xếp loại cú vào rổ: **Hoàn hảo** (không chạm vành hay bảng, lọt trong 35 % bán kính vành quanh tâm, +2), **Bóng sạch**
  (không chạm vành hay bảng, +1), **Đập bảng**, **lăn vành** (0); cộng thêm 2/3 điểm theo vị trí và thưởng chuỗi.
- **Đối kháng:** Đấu NPC 1v1, Đấu NPC 2v2 (Dễ / Vừa / Khó), Bạn bè 1v1 (online), 2v2 Online (thiếu người thì NPC lấp chỗ). Trận chiếm cả sân; online mỗi sân 1 trận một lúc trong mỗi phòng.

### 3.2 Luật trận
- **Cả sân, 2 rổ**, mỗi đội tấn công một rổ.
- **Chạm 11 điểm** thắng. Không có đồng hồ trận.
- **2 điểm** trong vạch, **3 điểm** ngoài vạch; úp rổ tính 2 điểm.
- Sau khi ghi điểm, đội kia nhận bóng ở cuối sân của mình.
- Kiểu arcade: không phạm lỗi, không luật 24 giây, không ném phạt.
- Trận **online** có giới hạn **6 phút**: hết giờ đội nhiều điểm hơn thắng, hòa thì bàn thắng vàng (PD-052). Trận với NPC không có đồng hồ.

### 3.3 Hành động và điều khiển
| Hành động | PC | Android (APK) | Cơ chế |
|---|---|---|---|
| Di chuyển | WASD | Cần điều khiển ảo trái | Tự dẫn bóng khi cầm bóng |
| Ném | Giữ **J**, thả | Giữ/thả nút Ném | **Vòng canh thời điểm** quanh cầu thủ; thả trong vùng xanh thì tỉ lệ vào cao; bị kèm sát thì vùng xanh hẹp lại |
| Giả ném | Chạm nhanh J | Chạm nhanh Ném | Lừa đối thủ nhảy chặn |
| Úp rổ | Shift rồi J khi gần rổ | Lướt rồi Ném | Gần như chắc vào, vẫn chặn được nếu đúng lúc |
| Cướp | **K** | Nút Cướp | Hình nón phía trước; hồi chiêu 0,6 s; hụt thì khựng ngắn |
| Chặn | **L / Space** | Nút Chặn | Nhảy đúng lúc bóng còn thấp gần người chặn |
| Lướt | **Shift** + hướng | Nút Lướt | Hồi chiêu ~1,5 s |
| Chuyền (2v2) | **I** | Nút Chuyền | Chuyền cho đồng đội gần nhất; chuyền tới người đang nhảy sát rổ thành alley-oop |

### 3.4 Bản sắc UIT
Cầu thủ là avatar của người chơi. NPC là sinh viên hư cấu. Không kỹ năng ngành, không siêu cú.

---

## 4. Thiết kế kỹ thuật

### 4.1 Góc nhìn top-down 3/4
- **Toạ độ 2,5D:** vị trí mặt sân `(x, y)` + độ cao `z`; vẽ ở `(x, y − z)`; luôn vẽ bóng đổ ở `(x, y)`.
- **Vào rổ:** bóng đi xuống qua mặt phẳng vành, nằm trong bán kính vành.
- **Chặn:** khoảng cách 3D giữa tay và bóng nhỏ hơn ngưỡng trong cửa sổ thời gian.
- **Y-sort** theo `y` mặt sân.
- **Camera:** sân cả 2 rổ rộng hơn màn hình, nên camera **trượt ngang theo bóng**, khóa trục dọc. Cần thử zoom ×1 và ×2 ở bản greybox.

### 4.2 Module (không thêm autoload, theo PD-018 / PD-045)
```
game/scripts/minigames/basketball/
  core/   BallSim, ShotSolver (dùng chung với Ném bóng), MatchRules, AthleteState, MatchSim (60 Hz)
  input/  Intent; LocalInput / AIInput / NetInput
  ai/     BasketballAI (chấm điểm hành động; độ khó trong .tres)
  view/   CourtView, AthleteView, BallView, HUD
  modes/  ShootoutMode (Ném bóng), VersusMode
game/scripts/gameplay/basketball_wiring.gd   (nối vào GameplayRoot như các *_wiring.gd khác)
game/data/minigames/basketball/*.tres        (tham số trận, độ khó AI)
```
- Một `MatchSim` cho cả offline (chạy trên máy) và online (chạy trên server, máy khách gửi `Intent`).
- Vào trận: `ModeController.request(MINIGAME)`; ra trận: `release(MINIGAME)`.
- Trận chạy trong scene sân riêng; không thêm node vào scene campus được sinh tự động.
- Tham số trong `.tres`: tốc độ, hồi chiêu, cửa sổ chặn, độ rộng vùng xanh, độ khó AI.

### 4.3 Vật lý bóng
Tự tích phân bước cố định (không `RigidBody2D`) để tất định. Trạng thái: cầm, dẫn, bay, bật vành/bảng, lăn, ngoài biên.

### 4.4 AI
Tấn công: xuyên rổ / ném / giả ném / lướt qua người, chấm theo khoảng cách, khoảng trống, tỉ số. Phòng thủ: đứng giữa người cầm bóng và rổ, nhảy chặn, cướp theo xác suất. Độ khó chỉ đổi tham số (phản ứng 400 / 250 / 150 ms).

### 4.5 Animation (paperdoll 16×32, 4 hướng)
Dẫn bóng 4 · lướt 2 · nhảy ném 3 · chặn 2 · cướp 2 · úp rổ 3 · ăn mừng 2 · bóng 4 khung xoay + bóng đổ. Khoảng 18 khung × 4 hướng × mỗi lớp paperdoll: **rủi ro art lớn nhất**. Theo `AGENTS.md`, art chỉ được sinh khi có yêu cầu rõ; làm greybox trước.

### 4.6 Online
- Server quyết định; tick 60 Hz, snapshot 20 Hz.
- Máy khách dự đoán chuyển động của mình, nội suy người khác ~100 ms; bóng luôn theo server.
- Bù trễ cho chặn/cướp tối đa 150 ms.
- Mất kết nối: NPC thay chỗ; vào lại trong 30 s thì nhận lại vị trí.
- **Elo:** K = 32, ban đầu 1200. 2v2 dùng Elo trung bình đội. Rời trận online tính thua.

### 4.7 Đã dựng ở G8 (17/11)
- **Lõi** (`core/`, không node, tất định): `MatchParams` (`match.tres`), `AthleteState`, `MatchRules`, `MatchSim`, `CourtFrame`, `ShotModel`.
  `MatchSim.step(intents)` chạy một tick 60 Hz; cùng seed và cùng `Intent` cho ra cùng trận từng byte; `snapshot()`/`restore()` cho G9.
  `BallSim` và `ShotSolver` của Ném bóng được dùng lại nguyên vẹn: bóng luôn bay trong hệ tọa độ của một rổ (`CourtFrame`).
- **Sân:** x dọc sân −480…480, y ngang sân −100…100, vành rổ ở (±440, 0), vạch 3 điểm bán kính 150 quanh vành. Đội 0 (Đỏ) tấn công rổ +x.
- **Hành động:** chạy 130 px/s (cầm bóng 112), lướt 10 tick hồi 90 tick, ném nhảy với vòng canh thời điểm (thả ở tick 17 ± 4 là xanh;
  bị kèm trong 40 px thì vùng xanh hẹp tới 40 %), giả ném (thả trước tick 7), úp rổ (J khi đang lướt hoặc giữ Shift trong 70 px quanh rổ),
  cướp (với tới 22 px phía trước ở tick 4; hụt thì đứng khựng 18 tick), chặn (tay cách bóng ≤ 16 px trong 14 tick đầu của cú ném, hoặc đánh bật
  bóng khỏi tay người đang ném/úp rổ), chuyền thấp cho đồng đội gần nhất (đối thủ đứng chắn bắt được), alley-oop (bắt bóng chuyền khi đang nhảy sát rổ).
- **Ném vào hay không là vật lý thật:** chất lượng canh thời điểm quyết định điểm rơi lệch tâm vành bao xa, rồi `BallSim` bay và chạm vành/bảng như Ném bóng.
- **AI** (`ai/BasketballAI`, `ai_easy/normal/hard.tres`): thấy sân trễ 24/15/9 tick, nghĩ lại mỗi 12/8/5 tick; có bóng thì úp rổ, ném khi trống,
  chuyền, lướt, giả ném, hoặc dẫn vòng qua người kèm; không bóng thì đứng chắn giữa người mình kèm và rổ nhà, thỉnh thoảng áp sát cướp, nhảy chặn.
- **Input:** `Intent` (hướng + nút theo mức, 24 bit); `LocalInput` đọc WASD và action `bb_throw/steal/block/dash/pass` (PD-046); `AIInput`.
- **Hiển thị** (`view/`): `VersusScreen` (màn 63:75), `VersusCourt`, `VersusHoop`, `AthleteView`, `VersusBall`, `VersusArt`. View chỉ đọc
  `AthleteState`; art lấy qua `VersusArt` từ `athlete_frames.json` và `versus_art.json`, thiếu file nào thì vẽ hình greybox. Đổi art không đụng lõi.
- **Luồng:** `VersusWiring` (thuộc `BasketballWiring`): Chọn kiểu đấu 61:150 → độ khó 61:292 → cách chơi 62:200 → trận → kết quả 64:161. Đấu NPC không tính Elo.
- **Test:** `match_rules_test`, `match_sim_test`, `basketball_ai_test`, `versus_menus_test`, `versus_test`.

### 4.8 Đã dựng ở G9 (17/11) – trận online, Elo
- **Server:** `ServerMatches` (`scripts/net/server_matches.gd`) giữ một `ServerMatch` cho mỗi sân của mỗi phòng, tick 60 Hz từ `NetServer`.
  `ServerMatch` (`basketball/net/`, không node, không socket) có phòng chờ rồi chạy `MatchSim`; snapshot 20 Hz.
- **Dây:** `NetMatch` là node con "Match" của mỗi `NetRoom`: RPC phòng chờ, `Intent` (kèm 2 cái trước đó, có số thứ tự), snapshot, sự kiện, kết quả.
- **Client:** `MatchClient` dự đoán chuyển động của mình (`MatchSim.step_movement`), vẽ người khác và bóng chậm 6 tick (100 ms), bóng theo server.
- **Bù trễ:** cướp và chặn xét theo vị trí người chơi đã thấy, lùi tối đa 9 tick (150 ms) (`MatchParams.lag_comp_ticks`).
- **Phòng chờ** (Figma 62:58, `VersusLobby`): Đội Đỏ / Đội Xanh lá, Đổi đội, Sẵn sàng, chủ trận Bắt đầu, ô trống do NPC lấp, mời người trong phòng
  (giới hạn 1 lời mời / 5 giây). Mở phòng chờ phải đứng ở sân. Sân đang có trận thì người khác chỉ vào xem được.
- **Rớt mạng:** ghế giữ theo tài khoản; NPC chơi thay; đăng nhập lại và vào phòng trong 30 giây thì nhận lại ghế; quá hạn hoặc bấm Rời trận là rời trận
  (tính thua; 1v1 kết thúc ngay).
- **Giờ trận:** 6 phút (PD-052); bảng điểm hiện đồng hồ; hòa khi hết giờ thì "Bàn thắng vàng".
- **Elo** (`EloRules`, PD-055): K = 32, đầu 1200, 2v2 lấy trung bình đội, người rời trận nhận điểm của bên thua. Trận có NPC không tính Elo nhưng vẫn lưu lịch sử.
  Lưu ở `ratings`, `matches`, `match_players` (schema 4) trong một transaction. Màn kết quả hiện Elo trước/sau và BXH Elo; thẻ Đối kháng ở menu sân hiện Elo.
- **Chat trong trận** là chat phòng (PD-054): ô chat vẫn hiện, gợi ý phím nhường chỗ.
- **Giả lập trễ để chơi thử:** chạy client với `-- --net-lag-ms 200` (bản phát hành bỏ qua).
- **Test:** `elo_test`, `versus_netcode_test` (đường truyền giả lập 100/200 ms, 10 % mất gói), `versus_online_test` (socket thật và trong shell).

---

## 5. Figma (đã vẽ, 15/11)
File: https://www.figma.com/design/x5P1rmDvcDGn8Jp3A7Yxiz · section **"Đối kháng bóng rổ (11–19)"** · flow prototype **"Đối kháng bóng rổ"** (bắt đầu ở màn 11).

| # | Màn | Node | Nội dung |
|---|---|---|---|
| 11 | Chọn trò ở sân | 61:49 | Hai thẻ Ném bóng / Đối kháng |
| 12 | Chọn kiểu đấu | 61:150 | NPC 1v1, NPC 2v2, Bạn bè 1v1, 2v2 Online |
| 13 | Chọn độ khó | 61:292 | Dễ / Vừa / Khó + bảng luật trận |
| 14 | Phòng chờ trận | 62:58 | Đội Đỏ / Đội Xanh lá, ô NPC nét đứt, mời bạn, Sẵn sàng / Bắt đầu |
| 15 | Cách chơi | 62:200 | Tab PC / Android, 8 hành động |
| 16 | HUD PC | 63:75 | Bảng điểm "ĐỎ 7 – 5 XANH · Chạm 11 · Lượt", vòng canh thời điểm, gợi ý vùng ném 2/3 điểm, chữ nổi "CHẶN!", gợi ý phím, ping, Esc |
| 17 | HUD Android | 63:201 | Cần điều khiển ảo; nút Ném (lớn), Chặn, Cướp, Lướt, Chuyền; nút II; vùng an toàn 48 px |
| 18 | Tạm dừng | 64:81 | Tiếp tục, Cách chơi, Cài đặt, Rời trận; "Trận online vẫn đang chạy" |
| 19 | Kết quả + Elo | 64:161 | Thắng/Thua, tỉ số, MVP, thống kê; Elo +18 → 1258; BXH Elo top 5 + dòng của mình; Đấu lại / Rời sân |

**Prototype:** 11 → 12 → 13 (NPC) hoặc 14 (online) → 15 → 16 → Esc → 18 → Tiếp tục / Cách chơi / Rời trận. Bấm bảng điểm ở 16 để mô phỏng hết trận → 19 → Đấu lại (14) / Rời sân (11). Có nút Esc quay lại ở 12, 13, 14.

**Màu đội:** Đỏ = `nhấn/phím E` (#c46c56), Xanh lá = `trạng thái/xong` (#527a49). Không dùng xanh dương.

---

## 6. Roadmap (theo ngày; khớp các bước G trong ONLINE_PLAN.md)
| Giai đoạn | Bước | Nội dung | Ước lượng |
|---|---|---|---|
| P0 | G6 | Mode `MINIGAME`; lõi `BallSim` / `ShotSolver` mới; chế độ Ném bóng (kéo chuột); điểm vào ở 2 sân sau Tòa C; điểm gửi server; test + CI. **G6a xong 16/11** (chơi được trên máy; HUD tối giản kiểu arcade, Luyện tập, tạm dừng riêng, phản hồi cú ném); **G6b xong 16/11** (điểm trên server theo điểm, BXH Tuần này / Mọi lúc, Đang xem, băng đô khi 1 lượt vào 20 quả) | 2 ngày |
| P1–P2 | G8 | Đấu NPC 1v1 và 2v2: Athlete, dẫn bóng, ném canh thời điểm, chặn, cướp, lướt, chuyền, alley-oop, luật 2/3 điểm chạm 11, camera, HUD, AI 3 mức. **Làm 17/11** (mục 4.7); art Athlete và sân vẽ bằng script theo yêu cầu của chủ dự án, cắm qua `AthleteView`/`VersusArt` | 5–6 ngày |
| P3–P4 | G9 | Online: `NetInput`, server chạy `MatchSim`, phòng chờ trận, NPC lấp chỗ, Elo + BXH, người xem | 4–6 ngày |
| P5 | G11 | APK Android (cảm ứng), animation đầy đủ, âm thanh, cân bằng | 2–3 ngày |

**P3–P4 cần** server headless + hệ thống phòng (G1–G3).

### Rủi ro
| Rủi ro | Mức | Giảm thiểu |
|---|---|---|
| Đọc độ cao khi nhảy ở góc 3/4 | Cao | Bóng đổ rõ, phóng đại `z`, greybox trước |
| Khối lượng animation paperdoll | Cao | Ít khung, tay/bóng là sprite riêng |
| Trùng phím J/I/C | Trung bình | Action `bb_*` + mode `MINIGAME` (PD-046) |
| Camera trượt ngang làm khó quan sát 2v2 | Trung bình | Thử zoom ×1; mũi tên chỉ người ngoài khung |
| Độ trễ WebSocket | Trung bình | Server quyết định, dự đoán, bù trễ có giới hạn; test 100–200 ms |
| Chọn nhầm polygon sân | Thấp | Đối chiếu toạ độ với Tòa C, chủ dự án duyệt ID ở G0 |

---

## 7. Còn mở
- Zoom camera khi đấu cả sân (hiện ×1, trượt ngang theo bóng: PD-053).
- Cân bằng: mọi con số nằm trong `match.tres` và `ai_*.tres`; chỉnh sau khi chủ dự án chơi thử (Cổng 2).
- Hằng số Elo (K, giá trị khởi đầu) chốt sau playtest.
- Vạch sân và cột rổ trên bản đồ campus (đợt art sau, cần yêu cầu riêng).

## Nguồn
- CrazyGames – Basketball Stars: https://www.crazygames.com/game/basketball-stars-2019
- Poki – Basketball Stars: https://www.poki.com/en/g/basketball-stars
- Pocket Gamer (bản Miniclip): https://www.pocketgamer.com/basketball-stars/review/
- Gamezebo (bản Miniclip): https://www.gamezebo.com/reviews/basketball-stars-review-shoot-to-thrill/
