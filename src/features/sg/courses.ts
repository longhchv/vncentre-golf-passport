/** Thẻ điểm có sẵn: chọn là điền par và chiều dài từng hố (yard). Nguồn: thẻ điểm giải, ban tổ chức phát. */
export interface CourseCard { id: string; event: string; course: string; par: number[]; tees: { tee: string; len: number[] }[] }

export const COURSE_CARDS: CourseCard[] = [
  {
    // Par và chiều dài trùng sân Lake (sân Marsh có hố 4 par 3, hố 5 par 4)
    id: 'anfarm-2027',
    event: 'Anfarm Cup 2027',
    course: 'Vinpearl Golf Hải Phòng – Lake',
    par: [4, 5, 4, 4, 3, 5, 4, 3, 4, 4, 5, 4, 3, 4, 4, 5, 3, 4],
    tees: [
      { tee: 'Black', len: [364, 521, 430, 435, 172, 585, 348, 181, 439, 404, 556, 365, 177, 449, 435, 534, 180, 418] },
      { tee: 'Blue', len: [364, 521, 332, 377, 172, 545, 312, 141, 351, 404, 513, 319, 177, 344, 335, 534, 151, 388] },
      { tee: 'White', len: [345, 472, 332, 377, 137, 500, 312, 141, 351, 278, 513, 319, 141, 344, 335, 474, 151, 388] },
      { tee: 'Red', len: [273, 422, 279, 319, 137, 449, 232, 141, 298, 278, 447, 265, 95, 289, 260, 474, 120, 325] },
      { tee: 'Orange', len: [233, 380, 250, 230, 90, 380, 232, 99, 298, 217, 383, 216, 95, 289, 260, 380, 120, 260] },
      { tee: 'Green', len: [230, 350, 220, 220, 80, 360, 220, 95, 220, 217, 370, 216, 90, 220, 230, 340, 90, 230] },
    ],
  },
]
