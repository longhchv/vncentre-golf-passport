/** Hướng đi trong ngành golf và học bổng các nước. Nguồn: trang chính thức của trường/tổ chức, xem ngày 24/12/2026. */
export const FUTURES_CHECKED = '2026-12-24'
export interface FutureLink { label: string; url: string }
export interface Future { key: string; vi: [string, string]; en: [string, string]; links: FutureLink[] }

export const COUNTRIES: Future[] = [
  { key: 'us',
    vi: ['Mỹ', 'Học bổng thể thao đại học qua NCAA, NAIA, NJCAA. Các việc cần chuẩn bị theo từng lớp nằm trong lộ trình bên trên.'],
    en: ['United States', 'College athletic scholarships through NCAA, NAIA and NJCAA. The steps for each grade are in the roadmap above.'],
    links: [{ label: 'NCAA Eligibility Center', url: 'https://web3.ncaa.org/ecwr3/' }] },
  { key: 'uk',
    vi: ['Anh (Scotland)', 'ĐH Stirling: học bổng thể thao 2.000 bảng mỗi năm, nhận cả sinh viên quốc tế. ĐH St Andrews: học bổng Saints Golf, có The R&A hỗ trợ. ĐH Robert Gordon: học bổng golf tới 8.500 bảng mỗi năm, số suất ít.'],
    en: ['United Kingdom (Scotland)', 'Stirling: sports scholarships worth £2,000 a year, international students included. St Andrews: Saints Golf scholarships supported by The R&A. Robert Gordon: golf scholarship of up to £8,500 a year, very few places.'],
    links: [
      { label: 'Stirling', url: 'https://stir.ac.uk/student-life/sport-at-stirling/performance-sport/golf' },
      { label: 'St Andrews', url: 'https://sport.wp.st-andrews.ac.uk/performance/scholarships/performance-golf/' },
      { label: 'Robert Gordon', url: 'https://www.rgu.ac.uk/study/finance-funding/funding-and-scholarships//rgu-golf-scholarship' }] },
  { key: 'au',
    vi: ['Úc', 'Nhiều trường có chương trình hỗ trợ và học bổng cho vận động viên, nhưng một phần chỉ dành cho vận động viên Úc. Cần hỏi từng trường xem có nhận sinh viên quốc tế không.'],
    en: ['Australia', 'Many universities run athlete support programmes and scholarships, but some are for Australian athletes only. Ask each university whether international students can apply.'],
    links: [
      { label: 'AIS', url: 'https://ais.gov.au/career-and-education/elite-athlete-university-scholarships' },
      { label: 'Bond', url: 'https://bond.edu.au/life-at-bond/sport-at-bond/scholarships-for-athletes' },
      { label: 'Griffith', url: 'https://griffith.edu.au/griffith-sports-college' }] },
  { key: 'asia',
    vi: ['Hàn Quốc, Nhật Bản', 'Học bổng chính phủ GKS (Hàn Quốc) và MEXT (Nhật Bản) xét theo học tập, không riêng cho golf. Diện thể thao tuỳ từng trường.'],
    en: ['South Korea, Japan', 'Government scholarships GKS (South Korea) and MEXT (Japan) are academic, not golf-specific. Sports admission depends on each university.'],
    links: [] },
]

export const MAJORS: Future[] = [
  { key: 'pgm',
    vi: ['Quản lý golf (PGA Golf Management)', 'Bằng cử nhân ở Mỹ kèm lộ trình thành hội viên PGA of America. Sinh viên quốc tế học được, ví dụ ở Florida Gulf Coast hay Coastal Carolina.'],
    en: ['Golf management (PGA Golf Management)', 'A US bachelor’s degree with a route to PGA of America membership. Open to international students, for example at Florida Gulf Coast or Coastal Carolina.'],
    links: [{ label: 'PGA of America', url: 'https://pga.org/membership/university-program/' }, { label: 'Florida Gulf Coast', url: 'https://catalog.fgcu.edu/programs/pga-golf-management-bs/' }, { label: 'Coastal Carolina', url: 'https://coastal.edu/business/pga' }] },
  { key: 'turf',
    vi: ['Khoa học cỏ và bảo dưỡng sân', 'Ra làm quản lý bảo dưỡng sân golf, sân vận động. ĐH Penn State có hệ 2 năm, 4 năm, sau đại học và học trực tuyến.'],
    en: ['Turfgrass science', 'Leads to golf course and stadium turf management. Penn State offers 2-year, 4-year, graduate and online programmes.'],
    links: [{ label: 'Penn State', url: 'https://plantscience.psu.edu/research/centers/turf/turfgrass-degrees-and-certificates' }] },
  { key: 'coach',
    vi: ['Huấn luyện và khoa học thể thao', 'Huấn luyện viên, thể lực, phân tích swing, tâm lý thi đấu. Có thể bắt đầu từ chứng chỉ HLV Golf Cộng đồng (CGI) và hỗ trợ lớp.'],
    en: ['Coaching and sports science', 'Coaching, fitness, swing analysis, sport psychology. A Community Golf Instructor (CGI) certificate and assisting in classes are good first steps.'],
    links: [] },
  { key: 'rules',
    vi: ['Luật golf và tổ chức giải', 'Trọng tài, điều hành giải, sự kiện thể thao. Bắt đầu bằng tình nguyện tại các giải và học luật golf.'],
    en: ['Rules and tournament operations', 'Refereeing, tournament and sports-event management. Start by volunteering at events and studying the Rules.'],
    links: [] },
  { key: 'more',
    vi: ['Các ngành khác quanh golf', 'Thiết kế sân, công nghệ và dữ liệu thể thao, truyền thông thể thao, du lịch và khách sạn, kinh doanh thiết bị.'],
    en: ['Other fields around golf', 'Course design, sports technology and data, sports media, tourism and hospitality, equipment business.'],
    links: [] },
]
