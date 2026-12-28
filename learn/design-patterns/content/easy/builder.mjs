// Lớp dành cho người mới của bài Builder.
export default {
  short: 'Món đồ có nhiều phần thì lắp từng bước, xong hết mới giao. Người đặt không cần biết bên trong lắp ra sao.',

  life: {
    scenes: [
      { h: 'Đặt máy bằng một dòng', t: 'Bạn nhận đơn ở cửa hàng máy tính. Mỗi máy, bạn viết một dòng cho thợ: “i5, 16, không, có, không”. Thợ hiểu theo thứ tự: CPU, RAM, card, WiFi, đèn.' },
      { h: 'Dòng phiếu gây lỗi', t: 'Bạn viết ngược hai chữ cuối, khách cần WiFi lại nhận máy có đèn. Bảng báo giá thì chép tay riêng. Máy đổi RAM, báo giá quên sửa.' },
      { h: 'Đọc tên từng món', t: 'Một người cầm công thức, đọc to từng món: “CPU i7”, “RAM 32”… Thợ nghe đủ mới ráp và giao máy. Nhân viên báo giá nghe đúng những câu đó rồi ghi ra giấy.' },
    ],
    map: [
      ['Người đọc công thức', 'Đọc từng món theo thứ tự', 'Director'],
      ['Những câu ai cũng nghe hiểu: “CPU…”, “RAM…”', 'Quy định có những bước nào', 'Builder (interface)'],
      ['Thợ lắp máy, nhân viên báo giá', 'Nghe từng bước rồi làm theo cách của mình', 'ConcreteBuilder'],
      ['Chiếc máy, bảng báo giá', 'Thứ nhận được khi đã xong', 'Product'],
    ],
    ask: { q: 'Cửa hàng muốn có thêm phiếu bảo hành, liệt kê đúng các món trong máy. Theo cách mới, bạn làm gì?', options: [
      { t: 'Chép danh sách món từ bảng báo giá sang', why: 'Đó là cách cũ. Lần sau máy đổi món, bạn lại phải nhớ sửa từng tờ.' },
      { t: 'Viết riêng một công thức cho phiếu bảo hành', why: 'Hai công thức cho cùng một máy thì sớm muộn cũng lệch nhau.' },
      { t: 'Thêm một người nghe, ghi các món thành phiếu bảo hành', ok: true, why: 'Công thức và người đọc giữ nguyên. Đây chính là ý của Builder.' } ] },
  },

  // Ý chính của `before` và `after`, chép từ hai đoạn đầy đủ bên dưới.
  gist: {
    before: {
      code: `class Pc {
  Pc(String cpu, int ram, String gpu,
     boolean wifi, boolean led) { … }
}

// Khách cần WiFi, không cần đèn
Pc a = new Pc("i5", 16, null, false, true);`,
      hot: ['new Pc("i5"'],
      say: 'Đây là dòng phiếu trong chuyện. Các món chỉ phân biệt nhau bằng thứ tự. Hai chữ cuối bị viết ngược: khách mất WiFi mà không ai báo lỗi.',
    },
    after: {
      code: `class Assembler {     // người đọc công thức
  void gamingPc(PcBuilder b) {  // b: người nghe
    b.cpu("i7");
    b.ram(32);
    b.gpu("RTX");
  }
}

boss.gamingPc(real);   // đọc cho thợ
Pc pc = real.build();  // đủ món mới giao máy
boss.gamingPc(quote);  // đọc cho người báo giá`,
      hot: ['b.cpu(', 'b.ram(', 'b.gpu('],
      say: '`boss` là người đọc công thức, `real` là thợ, `quote` là người báo giá. Gọi món bằng tên nên khó nhầm. Đọc cho thợ thì ra máy, đọc cho người báo giá thì ra bảng giá.',
    },
    key: 'Món đồ nhiều phần thì lắp từng bước, xong hết mới giao. Vẫn các bước đó, đổi người làm thì ra kết quả khác.',
  },

  cast: {
    boxes: [
      { story: 'Người đọc công thức', does: 'Biết cần món gì, theo thứ tự nào. Không cần biết cách ráp.', role: 'Director' },
      { story: 'Thợ lắp máy', does: 'Nghe món nào thì lấy món đó. Đủ hết mới ráp và giao. Hay gọi tắt là builder.', role: 'ConcreteBuilder' },
      { story: 'Chiếc máy', does: 'Thứ nhận được ở cuối. Đổi thợ thành nhân viên báo giá thì nhận bảng giá.', role: 'Product' },
    ],
    links: ['gọi từng món cho', 'làm ra'],
    note: 'Thợ và người báo giá cùng hiểu “CPU…”, “RAM…”. Bộ câu chung đó là interface Builder, trong code là `PcBuilder`. Có thể bỏ Director, người đặt máy tự gọi từng bước.',
  },

  when: {
    signs: ['Món đồ có nhiều phần, có phần cần, có phần không.', 'Hàm tạo nhận cả dãy giá trị, nhìn vào không biết cái nào là cái nào.', 'Cùng các bước đó mà cần cả máy lẫn bảng báo giá.'],
    why: 'Vì nơi cần món đồ không phải biết cách lắp. Mỗi bước có tên nên khó nhầm. Cách lắp nằm ở một chỗ, dễ sửa.',
    pros: ['Phần nào không cần thì bỏ qua bước đó.', 'Có một chỗ để kiểm tra thiếu đủ trước khi giao.'],
    cons: ['Nhiều class hơn.', 'Quên gọi một bước thì lúc viết code không ai nhắc.'],
    not: 'Món đồ chỉ có hai, ba phần và phần nào cũng bắt buộc. Khi đó hàm tạo là đủ.',
  },

  versus: 'template-method',

  before: {
    code: `class Pc {
  String cpu, gpu; int ram;
  boolean wifi, led;

  Pc(String cpu, int ram, String gpu,
     boolean wifi, boolean led) {
    this.cpu = cpu; this.ram = ram; this.gpu = gpu;
    this.wifi = wifi; this.led = led;
  }
}

class Main {
  public static void main(String[] args) {
    // Khách cần WiFi, không cần đèn
    Pc a = new Pc("i5", 16, null, false, true);
    System.out.println("Có WiFi: " + a.wifi);

    Pc b = new Pc("i7", 64, "RTX", true, true);
    System.out.println("Máy: RAM " + b.ram);
    System.out.println("Báo giá: CPU i7, RAM 32, card RTX");
  }
}`,
    read: [
      { at: 'String cpu, gpu; int ram;', to: 'boolean wifi, led;', say: 'Một chiếc máy nhớ năm thứ. `gpu` là card đồ họa. `wifi` và `led` là có hay không có.' },
      { at: 'Pc(String cpu, int ram', to: 'boolean wifi, boolean led)', say: 'Đây là dòng phiếu trong câu chuyện. Hàm tạo nhận năm giá trị, và chỉ phân biệt chúng bằng thứ tự.' },
    ],
    run: [
      { at: 'new Pc("i5", 16, null, false, true)', say: 'Máy văn phòng không có card nên phải điền `null`. Người viết định ghi “có WiFi, không đèn”, nhưng lỡ đảo hai giá trị cuối.', vars: { 'a.gpu': 'null', 'a.wifi': false, 'a.led': true } },
      { at: '"Có WiFi: "', say: 'Khách cần WiFi mà máy lại không có. Java không báo lỗi, vì hai giá trị đều là `boolean`.', out: 'Có WiFi: false' },
      { at: 'new Pc("i7", 64, "RTX", true, true)', say: 'Máy chơi game. Khách vừa đổi RAM từ 32 lên 64.', vars: { 'b.cpu': '"i7"', 'b.ram': 64, 'b.gpu': '"RTX"' } },
      { at: '"Máy: RAM "', say: 'Máy có RAM 64.', out: 'Máy: RAM 64' },
      { at: '"Báo giá: CPU i7', say: 'Bảng báo giá là một danh sách chép tay khác. Chỗ này quên sửa nên vẫn ghi 32.', out: 'Báo giá: CPU i7, RAM 32, card RTX' },
    ],
  },

  after: {
    code: `class Pc {
  String cpu, gpu; int ram;
  Pc(String cpu, int ram, String gpu) {
    this.cpu = cpu; this.ram = ram; this.gpu = gpu;
  }
}
interface PcBuilder {
  void cpu(String m);
  void ram(int gb);
  void gpu(String m);
}
class RealPcBuilder implements PcBuilder {
  String cpu, gpu; int ram;
  public void cpu(String m) { cpu = m; }
  public void ram(int gb) { ram = gb; }
  public void gpu(String m) { gpu = m; }
  Pc build() { return new Pc(cpu, ram, gpu); }
}
class QuoteBuilder implements PcBuilder {
  String text = "Báo giá:";
  public void cpu(String m) { text += " CPU " + m + "."; }
  public void ram(int gb) { text += " RAM " + gb + "."; }
  public void gpu(String m) { text += " Card " + m + "."; }
  String result() { return text; }
}
class Assembler {
  void gamingPc(PcBuilder b) {
    b.cpu("i7");
    b.ram(32);
    b.gpu("RTX");
  }
}

class Main {
  public static void main(String[] args) {
    Assembler boss = new Assembler();
    RealPcBuilder real = new RealPcBuilder();
    boss.gamingPc(real);
    Pc pc = real.build();
    System.out.println("Máy: RAM " + pc.ram);

    QuoteBuilder quote = new QuoteBuilder();
    boss.gamingPc(quote);
    System.out.println(quote.result());
  }
}`,
    read: [
      { at: 'class Pc {', to: 'int ram;', say: 'Món đồ cần làm ra. Để code ngắn, từ đây máy chỉ còn ba món.' },
      { at: 'interface PcBuilder {', to: 'void gpu(String m);', say: 'Những câu mà ai cũng nghe hiểu. Mỗi món là một phương thức có tên riêng. Muốn có lại WiFi thì thêm bước `wifi`, lúc gọi viết `b.wifi(true)`. Nhìn tên là biết, không lẫn với đèn như trước.' },
      { at: 'class RealPcBuilder', to: 'public void gpu(String m)', say: 'Người thợ. `m` là tên món được đọc, `gb` là số RAM. Nghe món nào thì ghi nhớ món đó vào thuộc tính của mình. Lúc này chưa có chiếc máy nào.' },
      { at: 'Pc build()', say: 'Nghe đủ rồi mới tạo máy và giao. Hàm tạo vẫn nhận theo thứ tự, nhưng chỉ còn một chỗ này gọi nó. Nơi bán hàng không phải nhớ thứ tự nữa. Muốn kiểm tra thiếu món thì cũng kiểm ở đây.' },
      { at: 'class QuoteBuilder', to: 'String result()', say: 'Nhân viên báo giá. Cũng nghe ba bước đó, nhưng nối thành chữ. `text += …` là viết thêm vào cuối chuỗi.' },
      { at: 'void gamingPc(PcBuilder b)', to: 'b.gpu("RTX")', say: 'Người đọc công thức. `b` là ai cũng được, miễn là theo `PcBuilder`. Công thức chỉ nằm ở một chỗ này.' },
    ],
    run: [
      { at: 'new Assembler()', say: 'Có một người đọc công thức.', vars: { boss: 'Assembler' } },
      { at: 'new RealPcBuilder()', say: 'Gọi một người thợ tới. Thợ chưa nghe món nào.', vars: { 'real.cpu': 'null', 'real.ram': 0, 'real.gpu': 'null' } },
      { at: 'b.cpu("i7")', say: '`boss.gamingPc(real)` chạy vào đây, `b` là người thợ. Đọc món đầu tiên.', vars: { 'real.cpu': '"i7"' } },
      { at: 'b.ram(32)', to: 'b.gpu("RTX")', say: 'Đọc tiếp hai món còn lại. Thợ ghi nhớ đủ ba món.', vars: { 'real.ram': 32, 'real.gpu': '"RTX"' } },
      { at: 'return new Pc(cpu, ram, gpu)', say: '`real.build()`: giờ chiếc máy mới được tạo ra và trao đi.', vars: { pc: 'i7, 32, RTX' } },
      { at: '"Máy: RAM "', say: 'Máy có RAM 32.', out: 'Máy: RAM 32' },
      { at: 'new QuoteBuilder()', say: 'Đổi người nghe: nhân viên báo giá.', vars: { 'quote.text': '"Báo giá:"' } },
      { at: 'b.cpu("i7")', to: 'b.gpu("RTX")', say: 'Vẫn đúng công thức lúc nãy, không sửa chữ nào. Lần này `b` là nhân viên báo giá, nên mỗi bước thêm một đoạn chữ.', vars: { 'quote.text': '"Báo giá: CPU i7. RAM 32. Card RTX."' } },
      { at: 'println(quote.result())', say: 'Báo giá khớp với máy, vì cả hai cùng nghe một công thức. Khách muốn RAM 64 thì chỉ sửa một dòng trong `gamingPc`.', out: 'Báo giá: CPU i7. RAM 32. Card RTX.' },
    ],
  },

  game: {
    plain: 'Bản đồ trường có hơn ba vạn ô nền, đặt tay không xuể. Trước khi phát hành, lập trình viên chạy một công cụ. Nó dựng từng bước: nền, hàng rào, đèn, nhà nháp (hình tạm), cây. Người chơi chỉ dùng bản đồ đã dựng.',
    bridge: [
      ['Thợ lắp máy', '`RealPcBuilder`', '`CampusPixelBuilder` (class con) gọi class cha `GateDemoBuilder` dựng phần chung, rồi tự dựng thêm nhà nháp và cây'],
      ['Chiếc máy', '`Pc`', 'Bản đồ trường, lưu thành file `CampusPixelArt.tscn`'],
      ['Người đặt máy', '`Main`', '`campus_pixel_cli.gd`: file lệnh mà lập trình viên chạy. Nó bảo “dựng đi” rồi lưu bản đồ'],
      ['Người đọc công thức', '`Assembler`', '**Không có riêng.** Builder tự giữ thứ tự các bước'],
      ['Bộ câu ai cũng hiểu', '`PcBuilder`', '**Không có.** Thiếu hai vai này nên game chỉ là biến thể'],
    ],
    read: {
      pixelBuild: [
        { line: 43, has: 'func build(root: Node2D)', t: '`root` là bản đồ có sẵn được đưa vào. Phương thức này sửa thẳng lên bản đồ đó.' },
        { line: 47, has: 'root.get_node("Phase02")', t: 'Tìm nhánh tên Phase02 trong bản đồ. Nhánh này chứa các vật giữ chỗ, tức là hình khối tạm.' },
        { line: 48, has: '_buildings(root, report)', t: 'Bước thêm tòa nhà nháp. Dòng ngay dưới là bước thêm cây.' },
        { line: 50, has: '_placeholder_visibility', t: 'Bước cuối: vật giữ chỗ nào đã có hình thay thế thì ẩn đi.' },
        { line: 51, has: 'return report', t: 'Trả về biên bản: bao nhiêu nhà, bao nhiêu cây, có lỗi gì. Bản đồ thì nằm ở `root`.' },
      ],
      pixelInit: [
        { line: 19, has: 'func _init', t: '`_init` là hàm tạo trong GDScript. Nó nhận dữ liệu bố cục và cấu hình.' },
        { line: 20, has: 'super(import_result, config)', t: 'Gọi hàm tạo của class cha trước, giống `super(…)` trong Java.' },
      ],
      ensure: [
        { line: 142, has: 'get_node_or_null', t: 'Tìm node theo tên. Không thấy thì được `null`.' },
        { line: 144, has: 'type.new()', t: 'Chưa có thì tạo node mới. Ba dòng dưới đặt tên và gắn nó vào bản đồ.' },
        { line: 149, has: 'return node', t: 'Dù là node cũ hay mới, nơi gọi đều nhận được một node dùng được.' },
        { line: 153, has: 'for child in', t: 'Đi qua từng node con cũ, gỡ ra rồi xóa. Nhờ vậy chạy lại không bị hai lớp cây chồng nhau.' },
      ],
    },
    good: 'Dữ liệu đổi thì chạy lại một lệnh là bản đồ được dựng lại cho khớp. Bản đồ nhỏ quanh cổng A và bản đồ cả trường dùng chung phần dựng nền, hàng rào, đèn.',
    bad: 'Phải đặt tay hơn ba vạn ô nền, bố cục đổi lại phải làm lại. Hoặc viết hai công cụ riêng cho hai bản đồ, sửa bên này dễ quên bên kia.',
    weak: 'Đây là biến thể. Không có Director riêng, cũng không có kiểu Builder chung. Thứ tự các bước viết sẵn trong builder, bên ngoài không đổi được.',
  },

  start: 'Giống như gọi một tô bún tự chọn món. Đầu tiên là…, sau đó…, người làm là…',

  // Bốn câu theo bốn kiểu hỏi: là gì, vì sao dùng, dùng ở đâu, khác pattern nào.
  say: [
    { id: 'bld-v1', text: 'Builder dùng khi cần tạo một object có [[nhiều phần]], gọi hàm tạo một lần thì [[dài và dễ nhầm]]. Việc tạo được giao cho [[một object riêng]] gọi là builder. Nó lắp [[từng bước]], [[xong hết]] mới trao sản phẩm. Vẫn các bước đó, đổi builder thì ra [[kết quả khác]].', extra: ['một câu if', 'trạng thái cũ'] },
    { id: 'bld-v9', text: 'Em dùng Builder vì bản đồ trường có [[rất nhiều phần]], riêng ô nền đã hơn ba vạn. Nếu không dùng, em phải [[đặt tay]] từng ô, bố cục đổi lại [[phải làm lại]]. Có builder, em chỉ cần [[chạy lại một lệnh]]. Bản đồ cổng A và bản đồ cả trường còn [[dùng chung]] phần dựng nền.', extra: ['gửi tin nhắn', 'hoàn tác'] },
    { id: 'bld-v3', text: 'Trong game, Builder dựng [[bản đồ trường]] từ dữ liệu. Class cha [[GateDemoBuilder]] lo phần chung như nền, hàng rào, đèn. Class con [[CampusPixelBuilder]] thêm nhà nháp và cây. File lệnh [[campus_pixel_cli.gd]] ra lệnh dựng rồi lưu thành [[CampusPixelArt.tscn]]. Việc này làm [[trước khi phát hành]], người chơi không chạy nó.', extra: ['điểm minigame', 'giữa trận đấu'] },
    { id: 'bld-v10', text: 'Cả hai đều làm theo từng bước. Với Builder, các bước do [[một object riêng]] làm, xong thì nhận được [[một sản phẩm]]. Với Template Method, [[class cha]] giữ thứ tự, rồi [[gọi xuống]] bước do [[class con]] viết. Builder lo việc [[tạo object]], còn Template Method lo cách làm một việc.', extra: ['một signal', 'bản lưu'] },
  ],
};
