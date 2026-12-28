# Định dạng nội dung một pattern

Mỗi pattern là một file `content/<id>.mjs` có `export default {…}`. `strategy.mjs` là bài mẫu: theo đúng cấu trúc, độ dài và
giọng văn của nó. `node build.mjs --check <id>` kiểm tra file và in lỗi.

## Quy tắc nội dung

1. **Không bịa.** Mọi class, method, file, dòng, luồng chạy đều phải đọc được trong code ở `HEAD`. Bộ build lấy đoạn code từ
   file thật và báo lỗi nếu tên hoặc dòng không tồn tại. Báo cáo viết theo commit `4c559c3f`; chỗ nào code nay đã khác thì
   ghi vào `drift`.
2. **Trung thực về mức độ áp dụng.** Memento, Builder, State là biến thể; Command chỉ một phần. Nói rõ thiếu gì.
3. **Văn phong.** Tiếng Việt tự nhiên như giảng viên giỏi nói với sinh viên, câu ngắn, giữ thuật ngữ tiếng Anh (Context,
   Subject, hook, loose coupling…). Không khẩu hiệu, không câu sáo, không emoji. Dùng `code` cho định danh, `**đậm**` tối đa
   một cụm mỗi đoạn. Giải thích thuật ngữ khi nó xuất hiện lần đầu.
4. **Ngắn.** Người học có khoảng 23–25 phút cho một pattern (9 hiểu, 6 game, 10 vấn đáp). Mỗi trường `text` tối đa khoảng 60 từ.
5. **Không chép sách.** Diễn giải bằng lời mình, kèm số trang. Code minh họa trong `stage1` phải tự viết, không lấy ví dụ
   của Head First (vịt, trạm thời tiết, remote, máy gumball, cà phê, home theater…); có thể nhắc tên ví dụ đó để người học
   tra sách.

## Trích dẫn

- Sách: `{ hf: 24, key: 'family of algorithms', note: 'định nghĩa Strategy' }`. `hf` là **số trang in**; trang PDF = `hf` + 38.
  `key` là cụm 2–6 từ tiếng Anh có thật trên trang đó, chỉ để máy kiểm tra, không hiển thị.
- Báo cáo: `{ rp: '7.2.1', note: '…' }`.
- Code: `{ s: 'snippetId' }` hoặc `{ s: 'snippetId', at: 205 }` (số dòng trong file thật).

## `snippets`

`id: { file, start, end, has, title }`: `file` tính từ gốc repo, `has` là chuỗi có trong dòng `start`. Đoạn ngắn nhất đủ hiểu,
tối đa 30 dòng. Không tự gõ code game vào nội dung.

## UML (`stage1.uml`, `stage2.uml`)

- `nodes`: `{ id, kind, role, name, members, x, y, tip }`. `kind`: `interface`, `abstract`, `class`, `enum`, `data`.
  `x`, `y` là ô lưới số nguyên (cột, hàng), tối đa 4 cột × 4 hàng. Tối đa 7 nút, mỗi nút tối đa 5 `members`, mỗi member tối đa
  30 ký tự. Trong `stage2` mỗi nút có `file` (class thật) và mọi member phải có trong file đó.
- `edges`: `{ from, to, kind, label, tip }`. `kind`: `inherit` (tam giác rỗng, nét liền), `realize` (tam giác rỗng, nét đứt),
  `assoc` (mũi tên mở, nét liền), `depend` (mũi tên mở, nét đứt), `aggregate` (hình thoi rỗng ở `from`), `compose` (hình thoi
  đặc ở `from`). Đặt nút để cạnh thẳng nối hai nút **không đi qua nút thứ ba**.

## Sơ đồ tuần tự (`stage1.seq`, `stage2.seq`)

`{ title, actors: [{ id, name }], steps: [{ from, to, msg, text, code?, ret? }] }`. 3–5 actor, 5–8 bước. `from` = `to` là tự gọi;
`ret: true` là mũi tên trả về. `code: { s, a, b }` tô sáng dòng `a`–`b` của snippet. `msg` tối đa 34 ký tự.

## Câu hỏi

- `quiz`: 10 câu, `level` 1–3, `stage` 1 hoặc 2, có `core: true` ở 5 câu quan trọng nhất. `options` 3–4 lựa chọn, đúng một câu
  `ok: true`, **mỗi lựa chọn có `why`** giải thích vì sao đúng/sai. Độ dài các lựa chọn tương đương nhau; vị trí đáp án đúng
  thay đổi. Phương án sai là hiểu lầm có thật của sinh viên. Ít nhất 3 câu đọc code (`s: 'snippetId'`).
- `cards`: 8 thẻ, mặt sau tối đa 35 từ.
- `viva`: 9 câu, `level` là `co-ban` (2), `ung-dung` (3), `tinh-huong` (2), `phan-bien` (2); năm câu cốt lõi có `kind` (xem “Đường chính và Đào sâu”).
  - `points`: 3–5 ý, tổng `w` = 10. `any` là danh sách cách diễn đạt được chấp nhận; trong một cách, `+` nghĩa là phải có đủ các
    cụm. So khớp không phân biệt hoa thường và dấu. Viết rộng: cả tiếng Việt lẫn tiếng Anh, 5–10 cách mỗi ý, cụm ngắn (1–3
    từ). `hint` là gợi ý khi thiếu ý (không lộ trọn đáp án).
  - `wrong`: 1–3 hiểu lầm: `{ any, fix }`; `any` phải đủ cụ thể để không bắt nhầm câu trả lời đúng.
  - `model`: câu trả lời mẫu nói được trong 30–45 giây (60–110 từ), phải tự chứa đủ các ý trong `points` (bộ build chấm thử
    `model` bằng chính `points`, phải được ≥ 9/10 và không dính `wrong`).
  - `memo`: mẹo nhớ một câu.
  - `follow`: 1–2 câu hỏi xoáy: `{ miss: 'pointId', q, points, model }` hỏi khi thiếu ý đó, hoặc `{ q, points, model }` hỏi khi trả
    lời tốt. `points` ở đây 2–3 ý, tổng 10.
- `id` của mọi thẻ, câu hỏi bắt đầu bằng tiền tố của pattern (`str-`, `obs-`, `tpl-`, `med-`, `fac-`, `mem-`, `bld-`, `sta-`, `cmd-`).

## Đường chính và Đào sâu

Trang có **đường chính** (ba chặng, ai cũng đi qua) và tab **Đào sâu** (không bắt buộc). Thầy cô chủ yếu hỏi miệng, nên đường chính chỉ
nhằm bốn ý: *là gì, vì sao dùng, dùng ở đâu trong game, khác pattern nào*. UML, sơ đồ tuần tự, code chạy từng dòng, code game và phần
báo cáo lệch code chỉ nằm ở Đào sâu. `build.mjs` chặn khi đường chính dài quá mức cho phép. `easy/strategy.mjs` là bài mẫu.

Các mục của đường chính trong `content/easy/<id>.mjs`:

- `life.scenes`: 2–3 cảnh, mỗi cảnh tối đa 34 từ, cả chuyện tối đa 110 từ. Đang ổn → rắc rối → sắp xếp lại. Chưa nói về code.
- `gist`: `before`, `after` là `{ code, hot, say }`, thêm `key` là một câu ý chính. `code` tối đa 12 dòng, chép từ `before.code`/`after.code`
  bên dưới (được bỏ bớt dòng; dòng `…` là chỗ lược; `{ … }` thay cho thân hàm). `hot` là chuỗi có trong 1–4 dòng đáng nhìn nhất.
  `say` nói ý chính bằng lời của câu chuyện, không dịch từng dòng. Đặt tên class của ví dụ khớp với câu chuyện.
- `cast`: 2–3 ô `{ story, does, role }`, `links` là lời nối giữa các ô (1–4 từ, đọc xuôi thành câu: ô trước + lời nối + ô sau), `note` một câu bổ
  sung. `role` là tên vai trong pattern. Đây là hình duy nhất của đường chính.
- `when`: `signs` (2–3 dấu hiệu nhận ra), `why` (vì sao dùng), `pros` và `cons` (mỗi bên tối đa 2), `not` (khi nào không cần).
- `versus`: id của pattern dễ nhầm nhất. Bảng so sánh lấy từ `content/compare.mjs`.
- `say`: đúng bốn khung câu, theo thứ tự `la-gi`, `vi-sao`, `o-dau`, `khac`.
- `game.plain`, `good`, `bad`, `weak`: lời thường, không giả định người đọc đã xem code. `game.bridge`: đường chính chỉ hiện cột 1 và cột 3.

So sánh chỉ viết ở `content/compare.mjs`, mỗi cặp một lần: `{ a, b, name?, same, rows, ask }`. `rows` có 3–4 dòng `[tên dòng, bên a, bên b]`, mỗi ô tối
đa 20 từ. Dòng đầu là *Hình dung* bằng chuyện đời thường. Tên dòng viết như câu hỏi của người mới (*Ai làm nó đổi*, *Để làm gì*), hai ô phải trả
lời cùng câu hỏi đó. `ask` là một câu hỏi để phân biệt và đáp án của từng bên. `game` là dòng *Trong game*, tự thêm khi cả hai thuộc chín pattern.

Trong `content/<id>.mjs`:

- `viva` có 9 câu. Năm câu cốt lõi mang `kind`: `la-gi` (v1), `vi-sao` (v9), `o-dau` (v3), `khac` (v2), `bay` (v7). Câu cốt lõi phải trả lời được mà không đọc
  code. Câu còn lại không có `kind`.
- Câu `khac` có thêm `sides` và `swap`. `sides` là hai bên `{ name, says }`: `name` là các tên gọi của pattern, `says` là những cách nói chỉ
  đúng với bên đó. Nói đặc điểm của bên này cho bên kia thì máy coi là nói ngược, không cho điểm và hiện `swap`.
  Câu hỏi thêm dạng so sánh cũng dùng được `sides` và `swap`.
- `test/answers/<id>.mjs` giữ câu trả lời kiểu sinh viên cho năm câu cốt lõi: `good` (ít nhất 3, phải từ 7 điểm), `bad` (phải dưới 7).
- `quiz`: năm câu `core` hỏi ý nghĩa, vì sao dùng, dùng ở đâu, so sánh; không có `s`. Viết câu mới thì dùng id mới (`-q11` trở đi) để điểm cũ không tính nhầm.
- `stage1.recall`, `stage2.recall`: trả lời được chỉ với đường chính.

## Lớp cho người mới (`content/easy/<id>.mjs`)

Người đọc chính của trang là sinh viên **nền tảng yếu**: viết được class đơn giản, nghe nói tới interface nhưng chưa chắc, chưa
biết GDScript, chưa hiểu game chạy online thế nào. `easy/strategy.mjs` là bài mẫu.

- `short`: một hai câu, không thuật ngữ khó. Nằm dưới tên pattern ở mọi bước.
- `life`: `scenes` (xem mục trên). `map`: bảng 3 cột (thứ trong chuyện, việc của nó, tên trong pattern).
  `ask`: một câu hỏi nhanh về chính câu chuyện, 3 lựa chọn, mỗi lựa chọn có `why`.
- `before`, `after`: cùng câu chuyện đó viết bằng Java chạy được, có `class Main` với `main`. Tối đa 48 dòng, mỗi dòng tối đa 60 ký
  tự, không cú pháp lạ (không lambda, generic chỉ khi bắt buộc và phải giải thích). Có thể cần `import java.util.*;` thì **không**
  viết dòng import, nói trong `say` nếu dùng `List`. `after` phải có đủ các class trong `stage1.uml`.
  - `read`: đọc từng phần `{ at, to?, say }`. `at` là chuỗi có trong dòng đầu, `to` là chuỗi trong dòng cuối (tìm từ `at` trở đi; `at`
    lấy dòng **đầu tiên** khớp, nên chọn chuỗi chỉ xuất hiện một lần).
  - `run`: máy chạy qua từng dòng `{ at, to?, say, vars?, out? }`. `vars` là giá trị máy đang nhớ **sau** bước đó, `out` là đúng dòng in ra màn
    hình. `test/java.test.mjs` chạy thật và so từng dòng in ra. `before.run` phải làm lộ ra rắc rối; `after.run` cho thấy đã hết.
- `game`: `plain` (tính năng nói cho người chưa chơi game, tối đa 45 từ), `bridge` (bảng 3 cột: trong chuyện, trong code ví dụ,
  trong game), `read` (`{ snippetId: [{ line, has, t }] }`, dịch code thật từng dòng ra tiếng Việt cho mọi snippet của `stage2.walk`, 2–5 dòng
  mỗi snippet, không trùng dòng đã có trong `walk.notes`), `good`, `bad`, `weak` (mỗi cái một hai câu nói được thành tiếng).
- `start`: câu mở đầu gợi ý cho ô “giảng lại cho người khác”.
- `say`: bốn khung câu (v1, v9, v3, v2). `text` 40–60 từ, câu ngắn, có 4–6 `[[từ khóa]]`; `extra` là 2 từ gây nhiễu rõ
  ràng sai. Nói đúng theo khung phải được ít nhất 7/10 với `points` của câu đó. Hai chỗ trống không được đổi chỗ cho nhau mà câu vẫn đúng.

Cách viết: mỗi câu một ý, dưới 20 từ. Thuật ngữ mới thì giải nghĩa ngay bằng lời thường; thuật ngữ đã có trong `easy/terms.mjs` tự bấm
được. Đơn giản hóa nhưng không được sai: chỗ nào game chỉ là biến thể thì vẫn nói là biến thể.
