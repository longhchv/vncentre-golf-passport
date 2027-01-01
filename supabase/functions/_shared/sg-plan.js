// TỰ DỰNG bằng "npm run sg-plan", đừng sửa tay. nguồn: 81b2e228c70421c4
// src/features/sg/engine.ts
const T = [
	[
		10,
		null,
		2.18,
		2.34,
		2.43,
		3.45
	],
	[
		20,
		null,
		2.4,
		2.59,
		2.53,
		3.51
	],
	[
		30,
		null,
		2.52,
		2.7,
		2.66,
		3.57
	],
	[
		40,
		null,
		2.6,
		2.78,
		2.82,
		3.71
	],
	[
		50,
		null,
		2.66,
		2.87,
		2.92,
		3.79
	],
	[
		60,
		null,
		2.7,
		2.91,
		3.15,
		3.83
	],
	[
		70,
		null,
		2.72,
		2.93,
		3.21,
		3.84
	],
	[
		80,
		null,
		2.75,
		2.96,
		3.24,
		3.84
	],
	[
		90,
		null,
		2.77,
		2.99,
		3.24,
		3.82
	],
	[
		100,
		2.92,
		2.8,
		3.02,
		3.23,
		3.8
	],
	[
		120,
		2.99,
		2.85,
		3.08,
		3.21,
		3.78
	],
	[
		140,
		2.97,
		2.91,
		3.15,
		3.22,
		3.8
	],
	[
		160,
		2.99,
		2.98,
		3.23,
		3.28,
		3.81
	],
	[
		180,
		3.05,
		3.08,
		3.31,
		3.4,
		3.82
	],
	[
		200,
		3.12,
		3.19,
		3.42,
		3.55,
		3.87
	],
	[
		220,
		3.17,
		3.32,
		3.53,
		3.7,
		3.92
	],
	[
		240,
		3.25,
		3.45,
		3.64,
		3.84,
		3.97
	],
	[
		260,
		3.45,
		3.58,
		3.74,
		3.93,
		4.03
	],
	[
		280,
		3.65,
		3.69,
		3.83,
		4,
		4.1
	],
	[
		300,
		3.71,
		3.78,
		3.9,
		4.04,
		4.2
	],
	[
		320,
		3.79,
		3.84,
		3.95,
		4.12,
		4.31
	],
	[
		340,
		3.86,
		3.88,
		4.02,
		4.26,
		4.44
	],
	[
		360,
		3.92,
		3.95,
		4.11,
		4.41,
		4.56
	],
	[
		380,
		3.96,
		4.03,
		4.21,
		4.55,
		4.66
	],
	[
		400,
		3.99,
		4.11,
		4.3,
		4.69,
		4.75
	],
	[
		420,
		4.02,
		4.19,
		4.4,
		4.83,
		4.84
	],
	[
		440,
		4.08,
		4.27,
		4.49,
		4.97,
		4.94
	],
	[
		460,
		4.17,
		4.34,
		4.58,
		5.11,
		5.03
	],
	[
		480,
		4.28,
		4.42,
		4.68,
		5.25,
		5.13
	],
	[
		500,
		4.41,
		4.5,
		4.77,
		5.4,
		5.22
	],
	[
		520,
		4.54,
		4.58,
		4.87,
		5.54,
		5.32
	],
	[
		540,
		4.65,
		4.66,
		4.96,
		5.68,
		5.41
	],
	[
		560,
		4.74,
		4.74,
		5.06,
		5.82,
		5.51
	],
	[
		580,
		4.79,
		4.82,
		5.15,
		5.96,
		5.6
	],
	[
		600,
		4.82,
		4.89,
		5.25,
		6.1,
		5.7
	]
];
const P = [
	[1, 1],
	[3, 1.04],
	[5, 1.23],
	[8, 1.5],
	[10, 1.61],
	[15, 1.78],
	[20, 1.87],
	[30, 1.98],
	[40, 2.06],
	[60, 2.2]
];
const COL = {
	T: 1,
	F: 2,
	R: 3,
	S: 4,
	X: 5
};
function interp(p, x) {
	if (x <= p[0][0]) return p[0][1];
	let i = p.findIndex(([d]) => x <= d);
	if (i < 0) i = p.length - 1;
	const [a, b] = [p[i - 1], p[i]];
	return a[1] + (b[1] - a[1]) * (x - a[0]) / (b[0] - a[0]);
}
const curve = (col) => T.filter((r) => r[col] != null).map((r) => [r[0], r[col]]);
const CURVES = [
	0,
	1,
	2,
	3,
	4,
	5
].map((c) => c ? curve(c) : []);
function expected(lie, dist) {
	if (!(dist > 0)) return 0;
	if (lie === "G") return interp(P, dist);
	return interp(CURVES[lie === "T" && dist < 100 ? COL.F : COL[lie]], dist);
}
const r2 = (x) => Math.round(x * 100) / 100;
const KEYS = [
	"tee",
	"app",
	"short",
	"putt",
	"long",
	"total"
];
const zero = () => ({
	tee: 0,
	app: 0,
	short: 0,
	putt: 0,
	long: 0,
	total: 0
});
const zstat = () => ({
	firAtt: 0,
	firHit: 0,
	gir: 0,
	scrAtt: 0,
	scr: 0,
	puttHoles: 0,
	threePutt: 0
});
function bandOf(cat, lie, d) {
	if (cat === "tee") return "tee";
	if (cat === "putt") return d <= 6 ? "p0" : d <= 21 ? "p1" : "p2";
	if (cat === "app") return d <= 150 ? "a1" : d <= 200 ? "a2" : "a3";
	if (lie === "S" && d <= 50) return "gS";
	if (d > 30) return "s3";
	return lie === "R" || lie === "X" ? "gR" : "gF";
}
const BAND_AREA = {
	tee: "long",
	a1: "long",
	a2: "long",
	a3: "long",
	s3: "short",
	gF: "short",
	gR: "short",
	gS: "short",
	p0: "putt",
	p1: "putt",
	p2: "putt"
};
const BANDS = Object.keys(BAND_AREA);
function holeDone(h) {
	if (!h || !(Number(h.len) > 0) || h.par < 3 || h.pos.some((p) => !(Number(p.d) > 0))) return false;
	return h.onGreen ? Number(h.fp) > 0 && h.putts >= 1 : h.onGreen === false;
}
function calcHole(h) {
	const starts = [{
		lie: "T",
		d: h.len
	}, ...h.pos];
	const sum = zero();
	const shots = [];
	let strokes = 0;
	let pens = 0;
	starts.forEach((s, i) => {
		const nx = starts[i + 1];
		const d = Number(s.d);
		const pen = nx?.pen ?? 0;
		const end = nx ? expected(nx.lie, Number(nx.d)) : h.onGreen ? expected("G", Number(h.fp)) : 0;
		const cat = s.lie === "T" && h.par >= 4 ? "tee" : d > 100 ? "app" : "short";
		const sg = expected(s.lie, d) - end - 1 - pen;
		sum[cat] += sg;
		strokes += 1 + pen;
		pens += pen;
		shots.push({
			n: i + 1,
			cat,
			lie: s.lie,
			d,
			pen,
			sg: r2(sg),
			band: bandOf(cat, s.lie, d)
		});
	});
	const putts = h.onGreen ? h.putts : 0;
	if (putts > 0) {
		const fp = Number(h.fp);
		sum.putt = expected("G", fp) - putts;
		strokes += putts;
		shots.push({
			n: starts.length + 1,
			cat: "putt",
			lie: "G",
			d: fp,
			pen: 0,
			sg: r2(sum.putt),
			putts,
			band: bandOf("putt", "G", fp)
		});
	}
	sum.long = sum.tee + sum.app;
	sum.total = sum.long + sum.short + sum.putt;
	const sg = Object.fromEntries(KEYS.map((k) => [k, r2(sum[k])]));
	const gir = strokes - putts <= h.par - 2;
	const first = h.pos[0];
	const stats = {
		firAtt: h.par >= 4 ? 1 : 0,
		firHit: h.par >= 4 && (!first || first.lie === "F") ? 1 : 0,
		gir: gir ? 1 : 0,
		scrAtt: gir ? 0 : 1,
		scr: !gir && strokes <= h.par ? 1 : 0,
		puttHoles: h.onGreen ? 1 : 0,
		threePutt: putts >= 3 ? 1 : 0
	};
	return {
		strokes,
		putts,
		pens,
		toPar: strokes - h.par,
		shots,
		sg,
		stats
	};
}
function calcRound(holes) {
	const out = {
		played: 0,
		strokes: 0,
		par: 0,
		toPar: 0,
		putts: 0,
		pens: 0,
		sg: zero(),
		per18: zero(),
		bands: {},
		holes: [],
		stats: zstat()
	};
	for (const h of holes) {
		if (!holeDone(h)) {
			out.holes.push(null);
			continue;
		}
		const c = calcHole(h);
		out.holes.push(c);
		out.played++;
		out.strokes += c.strokes;
		out.par += h.par;
		out.putts += c.putts;
		out.pens += c.pens;
		for (const k of KEYS) out.sg[k] += c.sg[k];
		for (const k of Object.keys(out.stats)) out.stats[k] += c.stats[k];
		for (const s of c.shots) {
			const b = out.bands[s.band] ??= {
				n: 0,
				sg: 0
			};
			b.n++;
			b.sg += s.sg;
		}
	}
	out.toPar = out.strokes - out.par;
	for (const k of KEYS) {
		out.sg[k] = r2(out.sg[k]);
		out.per18[k] = out.played ? r2(out.sg[k] * 18 / out.played) : 0;
	}
	return out;
}
const pct = (a, b) => b ? Math.round(a / b * 100) : null;
function aggregate(cs) {
	const n = cs.reduce((a, c) => a + c.played, 0);
	const k = n ? 18 / n : 0;
	const s = (f) => cs.reduce((a, c) => a + f(c), 0);
	const bands = {};
	for (const b of BANDS) {
		const m = s((c) => c.bands[b]?.n ?? 0);
		if (m) {
			const sg = s((c) => c.bands[b]?.sg ?? 0);
			bands[b] = {
				n: m,
				per18: r2(sg * k),
				perShot: r2(sg / m)
			};
		}
	}
	return {
		rounds: cs.length,
		score18: r2(s((c) => c.strokes) * k),
		bands,
		per18: Object.fromEntries(KEYS.map((x) => [x, r2(s((c) => c.sg[x]) * k)])),
		fir: pct(s((c) => c.stats.firHit), s((c) => c.stats.firAtt)),
		gir: pct(s((c) => c.stats.gir), n),
		scr: pct(s((c) => c.stats.scr), s((c) => c.stats.scrAtt)),
		threePutt: pct(s((c) => c.stats.threePutt), s((c) => c.stats.puttHoles)),
		putts18: r2(s((c) => c.putts) * k),
		pens18: r2(s((c) => c.pens) * k)
	};
}
const TARGETS$1 = [
	{
		hcp: 0,
		long: -3.7,
		short: -1.05,
		putt: -.65
	},
	{
		hcp: 5,
		long: -5.9,
		short: -2.05,
		putt: -1.45
	},
	{
		hcp: 10,
		long: -8.9,
		short: -3.35,
		putt: -2.05
	},
	{
		hcp: 15,
		long: -11.8,
		short: -4.55,
		putt: -2.65
	},
	{
		hcp: 20,
		long: -14.9,
		short: -6.05,
		putt: -3.55
	},
	{
		hcp: 25,
		long: -18,
		short: -7.75,
		putt: -4.65
	},
	{
		hcp: 30,
		long: -21.2,
		short: -9.45,
		putt: -5.75
	}
];
const AREAS = [
	"long",
	"short",
	"putt"
];
function target(hcp) {
	const v = (a) => r2(interp(TARGETS$1.map((t) => [t.hcp, t[a]]), Math.max(0, hcp)));
	const o = {
		long: v("long"),
		short: v("short"),
		putt: v("putt")
	};
	return {
		...o,
		total: r2(o.long + o.short + o.putt)
	};
}
const LEVEL_HCP = {
	10: 38,
	11: 30,
	12: 25,
	13: 20,
	14: 18,
	15: 16,
	16: 15,
	17: 12,
	18: 10,
	19: 8,
	20: 5
};
const defaultTarget = (level) => level == null ? 20 : LEVEL_HCP[Math.min(20, Math.max(10, level + 1))];
function insights(agg, ref) {
	const cats = AREAS.map((area) => ({
		area,
		gap: r2(agg.per18[area] - ref[area])
	}));
	const sorted = [...cats].sort((a, b) => a.gap - b.gap);
	const inArea = (a) => BANDS.filter((b) => BAND_AREA[b] === a && (agg.bands[b]?.n ?? 0) >= 3).sort((x, y) => agg.bands[x].per18 - agg.bands[y].per18);
	const below = sorted.filter((c) => c.gap < 0);
	const picks = [...below.flatMap((c) => inArea(c.area).slice(0, 1)), ...below[0] ? inArea(below[0].area).slice(1) : []];
	return {
		cats,
		best: sorted[2],
		focus: picks.slice(0, 3).map((b) => ({
			band: b,
			n: agg.bands[b].n,
			perShot: agg.bands[b].perShot
		}))
	};
}
// src/features/sg/plan.ts
const real = (r) => r.src !== "coach" && r.src !== "try" && r.b === "golf";
const dayBefore = (day, n) => new Date(Date.parse(`${day}T00:00:00Z`) - n * 864e5).toISOString().slice(0, 10);
function carries(rows, today) {
	const from = dayBefore(today, 90);
	const m = new Map();
	const use = rows.filter((r) => real(r) && r.ca != null && r.d >= from);
	const full = new Map();
	for (const r of use) if (r.n >= 3) full.set(r.c, Math.max(full.get(r.c) ?? 0, Number(r.ca)));
	for (const r of use) {
		if (Number(r.tg) > 0 && Number(r.ca) < .85 * (full.get(r.c) ?? 0)) continue;
		const o = m.get(r.c) ?? {
			n: 0,
			s: 0
		};
		m.set(r.c, {
			n: o.n + r.n,
			s: o.s + Number(r.ca) * r.n
		});
	}
	return new Map([...m].map(([c, o]) => [c, {
		n: o.n,
		avg: Math.round(o.s / o.n)
	}]));
}
const TARGETS = {
	a1: [
		110,
		125,
		140
	],
	a2: [
		160,
		175,
		190
	],
	s3: [
		40,
		60,
		80
	],
	gF: [15, 25],
	gR: [15, 25]
};
const WEDGES = [
	"pw",
	"gw",
	"sw",
	"lw"
];
const MEASURE = [
	"sw",
	"pw",
	"i9",
	"i7",
	"h5",
	"w5",
	"dr"
];
const round5 = (x) => Math.round(x / 5) * 5;
function rangePlan(rows, focus, today) {
	const known = [...carries(rows.filter((r) => r.d < today), today)].filter(([, v]) => v.n >= 3).map(([c, v]) => ({
		c,
		y: v.avg
	}));
	const mine = rows.filter((r) => r.d === today && real(r));
	const item = (club, tg, balls) => {
		const hit = mine.filter((r) => (club == null || r.c === club) && (tg === 0 || Number(r.tg) > 0 && Math.abs(Number(r.tg) - tg) <= Math.max(3, tg * .05)));
		const sum = (k) => hit.reduce((a, r) => a + r[k], 0);
		return {
			club,
			tg,
			balls,
			n: sum("n"),
			hits: sum("h")
		};
	};
	const near = (tg) => [...known].filter((k) => k.c !== "dr").sort((a, b) => Math.abs(a.y - tg) - Math.abs(b.y - tg))[0];
	const items = [];
	const bands = [];
	for (const { band } of focus) {
		if (bands.length === 2) break;
		let list = [];
		if (band === "tee") {
			const dr = known.find((k) => k.c === "dr");
			list = [item("dr", dr ? round5(dr.y) : 0, 10)];
		} else if (band === "a3") {
			const long = known.filter((k) => /^[wh]/.test(k.c)).sort((a, b) => b.y - a.y)[0];
			if (long) list = [item(long.c, round5(long.y), 10)];
		} else for (const tg of TARGETS[band] ?? []) {
			const k = band === "a1" || band === "a2" ? near(tg) : known.filter((x) => WEDGES.includes(x.c)).sort((a, b) => a.y - b.y).find((x) => x.y >= tg);
			if (k && (band === "a1" || band === "a2") && Math.abs(k.y - tg) > 15) continue;
			list.push(item(k?.c ?? null, tg, 10));
		}
		if (!list.length) continue;
		bands.push(band);
		items.push(...list.slice(0, bands.length === 1 ? 3 : 2));
	}
	if (items.length) return {
		mode: "focus",
		bands,
		items
	};
	if (known.length >= 3) {
		const sorted = [...known].sort((a, b) => a.y - b.y);
		return {
			mode: "aim",
			bands: [],
			items: [...new Set([
				0,
				1,
				2,
				3
			].map((i) => sorted[Math.round(i * (sorted.length - 1) / 3)]))].map((k) => item(k.c, round5(k.y), 10))
		};
	}
	return {
		mode: "measure",
		bands: [],
		items: MEASURE.map((c) => item(c, 0, 5))
	};
}
function planFor(x) {
	const cs = x.rounds.map(calcRound).filter((c) => c.played > 0).slice(-5);
	const focus = cs.length ? insights(aggregate(cs), target(x.target_hcp == null ? defaultTarget(x.level) : Number(x.target_hcp))).focus : [];
	return {
		...rangePlan(x.rows, focus, x.today),
		day: x.today
	};
}
export { carries, planFor, rangePlan };
