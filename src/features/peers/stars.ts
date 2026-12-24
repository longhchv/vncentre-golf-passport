/**
 * Golfer nổi tiếng khi còn nhỏ: đánh xa bao nhiêu, đạt gì (anh Long, 24/12/2026). Chỉ lấy điều báo đã đăng, mỗi mốc có link.
 * Không báo nào công bố đủ từng gậy của một người lúc nhỏ, nên chỉ ghi gậy có số. `yards` để đổi được sang mét.
 */
export interface Star {
  age: number; name: string; vi: string; en: string
  hits?: { club: 'dr' | 'wedge'; yards: number; vi: string; en: string }[]
  cm?: number; url: string; source: string; more?: [string, string]
}
const ST = { url: 'https://archive.seattletimes.com/archive/19900902/1090914/at-14-tiger-woods-is-tiger-with-capital-tee', source: 'Seattle Times' }
export const STARS: Star[] = [
  { age: 8, name: 'Tiger Woods', vi: 'Lần đầu đánh dưới 80 gậy cho 18 hố.', en: 'Broke 80 over 18 holes for the first time.', url: 'https://www.theopen.com/latest/2018/12/tiger-woods-profile', source: 'The Open' },
  { age: 9, name: 'Rory McIlroy', vi: 'Vô địch giải thế giới nhóm dưới 10 tuổi ở Doral, Mỹ.', en: 'Won the under-10 world championship at Doral, USA.', url: 'https://www.golfmonthly.com/features/the-game/things-you-didnt-know-about-rory-mcilroy-162335', source: 'Golf Monthly' },
  { age: 9, name: 'Michelle Wie', vi: 'Lần đầu đánh dưới par.', en: 'Broke par for the first time.', url: 'https://www.nbcsports.com/golf/news/article-golf-channel-newsroom-michelle-wie-timeline', source: 'NBC Sports' },
  { age: 10, name: 'Scottie Scheffler', vi: 'Xem một tay golf chuyên nghiệp tập, rồi đánh trúng cột sắt cách 85 yard ở quả thứ ba.', en: 'Watched a tour pro practise, then hit a metal pole 85 yards away on his third ball.', hits: [{ club: 'wedge', yards: 85, vi: 'cú đủ vòng', en: 'full swing' }], url: 'https://www.golfdigest.com/story/how-scottie-scheffler-got-so-good-randy-smith-instruction', source: 'Golf Digest' },
  { age: 10, name: 'Michelle Wie', vi: 'Đánh 64 gậy cho 18 hố, 6 gậy dưới par.', en: 'Shot 64 for 18 holes, 6 under par.', url: 'https://abcnews.com/WNT/story?id=129490&page=1', source: 'ABC News' },
  { age: 10, name: 'Tiger Woods', vi: 'Đã hai lần vô địch Junior World nhóm 10 tuổi trở xuống.', en: 'Had already won the Junior World 10-and-under title twice.', cm: 145, ...ST },
  { age: 11, name: 'Lucy Li', vi: 'Vượt vòng loại U.S. Women’s Open, nhỏ tuổi nhất tính đến lúc đó. Vòng đầu đánh 78 gậy.', en: 'Qualified for the U.S. Women’s Open, the youngest to do so at the time. Opened with a 78.', hits: [{ club: 'dr', yards: 230, vi: 'mức thường đánh', en: 'usual' }], cm: 155, url: 'https://deadspin.com/meet-lucy-li-the-11-year-old-golfer-playing-this-years-1593207439/', source: 'Deadspin', more: ['https://www.golfchannel.com/news/article-will-gray-11-year-old-li-steals-show-opening-round-78', 'Golf Channel'] },
  { age: 11, name: 'Rory McIlroy', vi: 'Đánh bằng par trên sân par 69 của câu lạc bộ mình.', en: 'Shot level par on his club’s par-69 course.', url: 'https://www.irishamerica.com/2012/03/rory-mcilroy-becomes-number-one/', source: 'Irish America' },
  { age: 12, name: 'Lydia Ko', vi: 'Handicap +2,1, được chọn vào đội tuyển New Zealand.', en: 'Played off +2.1 and was picked for New Zealand.', hits: [{ club: 'dr', yards: 240, vi: 'khi có gió xuôi', en: 'with a tailwind' }], url: 'https://www.nzherald.co.nz/nz/12-years-old-and-playing-for-new-zealand/2TUYVJJXGWH6NTKAG5AEASS5JI/', source: 'NZ Herald' },
  { age: 12, name: 'Michelle Wie', vi: 'Thắng phần lớn các giải trẻ, kể cả giải có các bạn nam.', en: 'Won most junior events, including ones with boys.', hits: [{ club: 'dr', yards: 300, vi: 'gần tới mức này', en: 'nearly this far' }], url: 'https://www.notablebiographies.com/news/Sh-Z/Wie-Michelle.html', source: 'Notable Biographies' },
  { age: 12, name: 'Tiger Woods', vi: 'Lần đầu đánh dưới 70 gậy cho 18 hố.', en: 'Broke 70 for 18 holes for the first time.', url: 'https://www.theopen.com/latest/2018/12/tiger-woods-profile', source: 'The Open' },
  { age: 12, name: 'Lexi Thompson', vi: 'Vượt vòng loại U.S. Women’s Open.', en: 'Qualified for the U.S. Women’s Open.', url: 'https://golfchannel.com/news/lexi-thompson-starts-strong-us-womens-open', source: 'Golf Channel' },
  { age: 13, name: 'Michelle Wie', vi: 'Vô địch giải nghiệp dư nữ toàn Mỹ trên sân công cộng, giải của người lớn.', en: 'Won the U.S. Women’s Amateur Public Links, an adult championship.', hits: [{ club: 'dr', yards: 295, vi: 'ước lượng một cú trên sân', en: 'one drive, estimated' }], cm: 182, url: 'https://www.espn.co.uk/golf/story?id=1555940', source: 'ESPN', more: ['https://www.lpga.com/athletes/michelle-wie/88106/bio', 'LPGA'] },
  { age: 13, name: 'Scottie Scheffler', vi: 'Đánh 72 gậy ở vòng cuối giải trẻ Byron Nelson, đấu với các anh lớn hơn.', en: 'Shot a final-round 72 at the Byron Nelson Junior against older players.', url: 'https://www.wfaa.com/article/sports/golf/scottie-scheffler-pga-tour-fedex-cup-jordan-spieth-dallas-texas-history-will-zalatoris/287-e50193b5-ef1c-4093-9eab-b813081d09fc', source: 'WFAA' },
  { age: 14, name: 'Tiger Woods', vi: 'Có vòng 63 gậy, 7 gậy dưới par.', en: 'Had a round of 63, 7 under par.', hits: [{ club: 'dr', yards: 265, vi: 'mức thường đánh', en: 'usual' }, { club: 'dr', yards: 310, vi: 'xa nhất, trong cuộc thi đánh xa', en: 'longest, in a long-drive contest' }], cm: 175, ...ST },
  { age: 14, name: 'Lydia Ko', vi: 'Vô địch NSW Open ở Sydney, một giải chuyên nghiệp.', en: 'Won the NSW Open in Sydney, a professional event.', url: 'https://thegentlewoman.co.uk/library/lydia-ko', source: 'The Gentlewoman' },
  { age: 15, name: 'Jordan Spieth', vi: 'Đánh 62 gậy vòng cuối, vô địch giải trẻ Byron Nelson với cách biệt 11 gậy.', en: 'Shot 62 to win the Byron Nelson Junior by 11 shots.', url: 'https://www.news4jax.com/sports/2026/05/10/spieth-and-scheffler-are-one-leg-from-the-career-grand-slam-it-looks-farther-away-for-spieth/', source: 'News4Jax' },
  { age: 17, name: 'Lexi Thompson', vi: 'Đánh U.S. Women’s Open, thuộc nhóm phát bóng xa nhất buổi sáng vòng một.', en: 'Played the U.S. Women’s Open, among the longest hitters of the first morning.', hits: [{ club: 'dr', yards: 274, vi: 'trung bình vòng một', en: 'first-round average' }], url: 'https://golfchannel.com/news/lexi-thompson-starts-strong-us-womens-open', source: 'Golf Channel' },
]
/** Cùng tuổi trước; `others` là các tuổi còn lại, gần tuổi này xếp trên. */
export function starsFor(years: number) {
  const same = STARS.filter((s) => s.age === years)
  const others = STARS.filter((s) => s.age !== years).sort((a, b) => Math.abs(a.age - years) - Math.abs(b.age - years) || a.age - b.age)
  return { same, others }
}
