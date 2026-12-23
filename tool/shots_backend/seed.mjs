// Seeds the THROWAWAY screenshot database: one test user per role and made-up sample data (long Kerala names, ₹ amounts,
// this week's works) so phone screens show realistic content. Run by tool/shots_backend.sh from inside the backend copy
// (.ux/.backend), never against any other database.
//
//   node _shots_seed.mjs --if-empty   seed only when the database has no users
//   node _shots_seed.mjs --wipe       drop the test database and seed again
//
// Test passwords are random, written only to .ux/.auth/test-users.json (git-ignored, mode 600) and never printed.
import './_shots_guard.mjs';
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import dotenv from 'dotenv';
import mongoose from 'mongoose';

dotenv.config({ path: path.resolve('.env'), override: true });
const URI = process.env.MONGO_URI || '';
if (!/^mongodb:\/\/127\.0\.0\.1:27099\/nizan_shots$/.test(URI)) {
  console.error('SAFETY: refusing to seed. MONGO_URI must be mongodb://127.0.0.1:27099/nizan_shots.');
  process.exit(1);
}
const AUTH_DIR = path.resolve('../.auth');
const MEDIA_DIR = path.resolve('../_media');
const USERS_FILE = path.join(AUTH_DIR, 'test-users.json');
const args = new Set(process.argv.slice(2));

const load = async (name) => (await import(`./models/${name}.js`)).default;
const [User, Employee, Region, District, Package, Customer, Lead, Booking, Vehicle, InventoryProduct, Expense, Collection,
  Notification, PortfolioItem, Review, ArtistWorkReview, Consultation] = await Promise.all(
  ['User', 'Employee', 'Region', 'District', 'Package', 'Customer', 'Lead', 'Booking', 'Vehicle', 'InventoryProduct', 'Expense',
    'Collection', 'Notification', 'PortfolioItem', 'Review', 'ArtistWorkReview', 'Consultation'].map(load));

await mongoose.connect(URI, { serverSelectionTimeoutMS: 5000 });
if (mongoose.connection.host !== '127.0.0.1' || mongoose.connection.port !== 27099) {
  console.error('SAFETY: connected somewhere unexpected; stopping.');
  process.exit(1);
}

if (args.has('--wipe')) {
  await mongoose.connection.dropDatabase();
  console.log('• Test database wiped');
} else if (args.has('--if-empty') && (await User.estimatedDocumentCount()) > 0) {
  console.log('• Test database already seeded (use reseed to start over)');
  await mongoose.disconnect();
  process.exit(0);
}

// ---------- helpers ----------
const IST = 5.5 * 3600 * 1000;
const dayKey = (offset) => new Date(Date.now() + IST + offset * 86400000).toISOString().slice(0, 10);
const at = (offset, hh, mm = 0) => new Date(`${dayKey(offset)}T${String(hh).padStart(2, '0')}:${String(mm).padStart(2, '0')}:00+05:30`);
const pick = (list, i) => list[i % list.length];
const phone = (i) => `+91 9${String(846000000 + i * 7919).slice(0, 9)}`;
const report = [];
async function step(label, fn) {
  try {
    const n = await fn();
    report.push(`${label}: ${n}`);
  } catch (err) {
    report.push(`${label}: FAILED (${err.message.split('\n')[0].slice(0, 160)})`);
  }
}

// ---------- pictures for portfolio tiles (made here, no downloads) ----------
const CRC = new Int32Array(256).map((_, n) => { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; return c; });
const crc32 = (buf) => { let c = -1; for (const b of buf) c = CRC[(c ^ b) & 0xff] ^ (c >>> 8); return (c ^ -1) >>> 0; };
const chunk = (type, data) => {
  const len = Buffer.alloc(4); len.writeUInt32BE(data.length);
  const td = Buffer.concat([Buffer.from(type), data]); const crc = Buffer.alloc(4); crc.writeUInt32BE(crc32(td));
  return Buffer.concat([len, td, crc]);
};
function png(w, h, [a, b, c]) {
  const raw = Buffer.alloc((w * 3 + 1) * h);
  for (let y = 0; y < h; y++) {
    raw[y * (w * 3 + 1)] = 0;
    for (let x = 0; x < w; x++) {
      const t = y / h, s = x / w;
      const face = Math.hypot(x - w * 0.5, y - h * 0.38) < w * 0.2 ? 0.35 : 0;
      const band = Math.abs(s - t) < 0.08 ? 0.12 : 0;
      for (let k = 0; k < 3; k++) {
        const v = a[k] * (1 - t) + b[k] * t + (c[k] - a[k]) * (face + band);
        raw[y * (w * 3 + 1) + 1 + x * 3 + k] = Math.max(0, Math.min(255, Math.round(v)));
      }
    }
  }
  const ihdr = Buffer.alloc(13); ihdr.writeUInt32BE(w, 0); ihdr.writeUInt32BE(h, 4); ihdr[8] = 8; ihdr[9] = 2;
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr), chunk('IDAT', zlib.deflateSync(raw)), chunk('IEND', Buffer.alloc(0))]);
}
const PALETTES = [
  [[96, 26, 41], [201, 166, 107], [245, 224, 210]], [[181, 71, 92], [250, 236, 228], [120, 40, 50]],
  [[40, 30, 28], [201, 166, 107], [240, 210, 190]], [[201, 166, 107], [96, 26, 41], [255, 240, 230]],
  [[120, 90, 80], [235, 215, 200], [96, 26, 41]], [[60, 20, 30], [181, 71, 92], [250, 220, 200]],
];
fs.mkdirSync(MEDIA_DIR, { recursive: true });
for (let i = 0; i < 12; i++) fs.writeFileSync(path.join(MEDIA_DIR, `look-${String(i + 1).padStart(2, '0')}.png`), png(270, 480, pick(PALETTES, i)));
const picture = (i) => `http://localhost:${process.env.SHOTS_PORT || 8765}/shots-media/look-${String((i % 12) + 1).padStart(2, '0')}.png`;

// ---------- places, packages, people ----------
const region = await Region.create({ name: 'Central Kerala' });
const districts = await District.insertMany(['Ernakulam', 'Thrissur', 'Kozhikode', 'Thiruvananthapuram', 'Malappuram'].map((name) => ({ name, region: region._id })));
const packages = await Package.insertMany([
  { name: 'Bridal Makeup — Signature HD with Hairstyling & Draping', price: 45000, advanceAmount: 6750 },
  { name: 'Engagement Makeup', price: 18000, advanceAmount: 2700 },
  { name: 'Reception Airbrush Makeup', price: 25000, advanceAmount: 3750 },
  { name: 'Party Makeup', price: 6500, advanceAmount: 975 },
]);

const ARTISTS = ['Sreelakshmi Unnikrishnan Nair', 'Fathima Nasreen Abdul Rahman', 'Anjali Krishnakumar Menon', 'Rinsha Mohammed Ashraf',
  'Aiswarya Gopalakrishnan Pillai', 'Neethu Mariya Joseph Kallarakkal'];
const DRIVERS = ['Muhammed Shafeeq Puthiyaveettil', 'Abdul Jaleel Kunhimoideen', 'Sebastian Varghese Thekkumpuram'];
const artists = await Employee.insertMany(ARTISTS.map((name, i) => ({
  name, type: i < 5 ? 'in-house' : 'outsource', artistRole: 'artist', phone: phone(i), status: 'active', category: 'creative',
  regionId: region._id, districtId: districts[i % 5]._id, specialization: 'Bridal makeup', skills: i % 3 === 2 ? ['makeup'] : ['makeup', 'hair', 'draping'],
})));
const drivers = await Employee.insertMany(DRIVERS.map((name, i) => ({ name, type: 'in-house', artistRole: 'driver', phone: phone(40 + i), status: 'active', category: 'operations' })));
const staffNames = {
  admin: 'Admin — Test Account', manager: 'Manoj Kumar Pattathil', crm: 'Shahana Sherin Kottakkal', sales: 'Arjun Vijayaraghavan Nambiar',
  artist_head: 'Divya Lakshmi Ramachandran', ceo: 'Nizar Ahammed Kunnath', accounts: 'Jisha Thomas Kuriakose', fleet_manager: 'Rajesh Balakrishnan',
  inventory_manager: 'Sajna Basheer', marketing_admin: 'Haritha Suresh Menon', stylist: 'Ameena Fathima Kalathingal',
};
const headEmp = await Employee.create({ name: staffNames.artist_head, type: 'in-house', artistRole: 'artist', status: 'active', category: 'creative', phone: phone(60) });

// ---------- one login per role ----------
const ROLES = [
  ['admin', 'admin'], ['manager', 'manager'], ['crm', 'crm'], ['sales', 'sales'], ['artist', 'artist'], ['artistHead', 'artist_head'],
  ['ceo', 'ceo'], ['accounts', 'accounts'], ['fleetManager', 'fleet_manager'], ['driver', 'driver'], ['inventoryManager', 'inventory_manager'],
  ['marketingAdmin', 'marketing_admin'], ['stylist', 'stylist'],
];
const creds = {};
const users = {};
for (const [appRole, role] of ROLES) {
  const password = crypto.randomBytes(18).toString('base64url');
  const email = `${appRole.toLowerCase()}@shots.test`;
  const extra = {
    artist: { employeeId: artists[0]._id, name: ARTISTS[0] },
    artist_head: { employeeId: headEmp._id, artistHead: true },
    driver: { employeeId: drivers[0]._id, name: DRIVERS[0] },
    inventory_manager: { inventoryAccess: true, inventoryManage: true },
  }[role] ?? {};
  users[appRole] = await User.create({ name: staffNames[role] ?? role, email, password, role, active: true, ...extra });
  creds[appRole] = { email, password, role };
}
fs.mkdirSync(AUTH_DIR, { recursive: true });
fs.writeFileSync(USERS_FILE, JSON.stringify(creds, null, 2), { mode: 0o600 });
fs.chmodSync(USERS_FILE, 0o600);

// ---------- sample data ----------
const BRIDES = ['Sreenanda Prasanth Kurup', 'Hiba Fathima Thottathil', 'Ann Mariya Chacko Puthenpurackal', 'Gopika Unnikrishnan',
  'Nafla Sherin Kunnummal', 'Devananda Rajesh Pillai', 'Ayisha Nourin Chalil', 'Merin Elizabeth Varghese', 'Sandra Suresh Babu',
  'Shifna Abdul Majeed Kizhakkethil', 'Aparna Balachandran Nair', 'Riya Rose Thomas'];
const PLACES = ['Le Méridien Convention Centre, Maradu, Ernakulam', 'Lulu Bolgatty International Convention Centre, Mulavukad',
  'Sree Guruvayurappan Auditorium, Thrissur', 'Calicut Trade Centre, Kozhikode', 'Mascot Hotel, Thycaud, Thiruvananthapuram',
  'Kottakkal Arya Vaidya Sala Hall, Malappuram'];
const STATUS = ['confirmed', 'confirmed', 'pending', 'confirmed', 'completed', 'confirmed'];

let bookings = [];
await step('customers', async () => (await Customer.insertMany(BRIDES.map((name, i) => ({
  name, email: `bride${i + 1}@example.test`, phone: phone(100 + i), eventDate: at(i - 2, 9), status: i % 4 === 3 ? 'Prospect' : 'Active',
})))).length);

await step('bookings', async () => {
  const docs = [];
  for (let i = 0; i < 22; i++) {
    const offset = i - 8; // 8 days ago … 13 days ahead
    const pkg = pick(packages, i);
    const day = dayKey(offset);
    // the test artist (artists[0]) led every past work, so her portfolio has 8 finished works
    const lead = offset < 0 ? artists[0] : artists[i % 6];
    const art = [lead, artists[(i + 2) % 6]].slice(0, i % 3 === 0 ? 2 : 1);
    docs.push({
      customerName: pick(BRIDES, i), phone: phone(100 + (i % 12)), service: pkg.name, packageId: pkg._id,
      bookingDate: at(offset - 30 - i, 11), selectedDates: [day], serviceStart: at(offset, 6 + (i % 3) * 3), serviceEnd: at(offset, 9 + (i % 3) * 3),
      totalPrice: pkg.price + (i % 4) * 2500, advanceAmount: pkg.advanceAmount, collectedAmount: offset < 0 ? pkg.price : pkg.advanceAmount,
      workType: 'client', status: offset < 0 ? 'completed' : pick(STATUS, i), districtId: districts[i % 5]._id, regionId: region._id,
      salesPersonId: users.sales._id, createdBy: users.sales._id, createdByName: staffNames.sales, origin: 'staff', company: 'team_n',
      venue: pick(PLACES, i), location: pick(PLACES, i),
      assignedStaff: art.map((a, k) => ({ employeeId: a._id, artistName: a.name, role: k ? 'assistant' : 'lead', phone: a.phone, works: ['makeup'] })),
      driverId: i % 2 ? drivers[i % 3]._id : undefined, driverName: i % 2 ? drivers[i % 3].name : '',
      tripStatus: offset < 0 ? 'completed' : i % 2 ? 'assigned' : 'unassigned',
      bookingItems: [{ packageId: pkg._id, service: pkg.name, selectedDates: [day], startTime: '06:00', endTime: '09:00', totalPrice: pkg.price, advanceAmount: pkg.advanceAmount }],
    });
  }
  bookings = await Booking.insertMany(docs);
  return bookings.length;
});

await step('leads', async () => {
  const SOURCES = ['Instagram', 'WhatsApp', 'Profile Awareness', 'Meta Ad'];
  const LS = ['New', 'Contacted', 'Qualified', 'Follow-up', 'New', 'Follow-up', 'Lost', 'Converted'];
  const NAMES = [...BRIDES, 'Krishnapriya Ajayakumar Warrier', 'Fidha Thasni Parambil', 'Jesna Joy Mathew', 'Lakshmi Nandana Sasidharan',
    'Sumayya Beevi Kunjumon', 'Athira Mohanan Kizhakkedathu', 'Nimisha Paul Chittilappilly', 'Ramsheena Kader'];
  return (await Lead.insertMany(Array.from({ length: 30 }, (_, i) => ({
    name: pick(NAMES, i), phone: phone(200 + i), source: pick(SOURCES, i), eventType: pick(['Wedding', 'Engagement', 'Reception', 'Haldi'], i),
    leadDate: at(-(i % 9), 10), enquiryDate: at(-(i % 9), 10), eventDate: at(20 + i * 3, 9), followUpDate: at((i % 5) - 2, 11),
    assignedTo: users.sales._id, createdBy: users.sales._id, createdByName: staffNames.sales, status: pick(LS, i),
    priority: pick(['Hot', 'Warm', 'Nurture', 'Cold'], i), districtId: districts[i % 5]._id, regionId: region._id,
    notes: i % 3 ? '' : 'Asked for the signature bridal package with draping; wants a trial in the first week of January.',
  })))).length;
});

await step('vehicles', async () => (await Vehicle.insertMany([
  { name: 'Toyota Innova Crysta', registrationNumber: 'KL-07-CU-4521', type: 'car', category: 'mpv', fuelType: 'diesel', driverId: drivers[0]._id, status: 'running', ownershipType: 'in_house' },
  { name: 'Maruti Suzuki Ertiga', registrationNumber: 'KL-08-BZ-1187', type: 'car', category: 'mpv', fuelType: 'petrol', driverId: drivers[1]._id, status: 'running', ownershipType: 'in_house' },
  { name: 'Force Traveller 12-seater', registrationNumber: 'KL-11-AK-9034', type: 'van', category: 'tempo_traveller', fuelType: 'diesel', driverId: drivers[2]._id, status: 'under_service', ownershipType: 'rented' },
  { name: 'Hyundai Creta', registrationNumber: 'KL-01-CF-7762', type: 'car', category: 'suv', fuelType: 'petrol', status: 'running', ownershipType: 'in_house' },
])).length);

await step('stock', async () => (await InventoryProduct.insertMany([
  ['Huda Beauty #FauxFilter Luminous Matte Foundation', 'Huda Beauty', 'Toffee 350G', 'Foundation', 3, 3950],
  ['MAC Studio Fix Fluid SPF 15', 'MAC', 'NC42', 'Foundation', 1, 3600], ['Kryolan TV Paint Stick', 'Kryolan', 'FS 38', 'Foundation', 6, 1450],
  ['Anastasia Beverly Hills Brow Wiz', 'ABH', 'Dark Brown', 'Eyes', 0, 2450], ['Charlotte Tilbury Airbrush Flawless Setting Spray', 'Charlotte Tilbury', '', 'Setting', 2, 3300],
  ['Bobbi Brown Corrector', 'Bobbi Brown', 'Dark Bisque', 'Concealer', 4, 3100], ['Ardell Demi Wispies Lashes (pair)', 'Ardell', '', 'Lashes', 24, 450],
  ['Kryolan Dermacolor Camouflage Creme', 'Kryolan', 'D 32', 'Concealer', 2, 1900], ['Laura Mercier Translucent Loose Setting Powder', 'Laura Mercier', 'Translucent', 'Powder', 5, 3700],
  ['Bridal hair accessories kit — jasmine strings + pins', 'Team N', '', 'Hair', 12, 850],
].map(([name, brand, shade, category, quantity, price], i) => ({ name, brand, shade, category, quantity, price, lowStockThreshold: 2, owner: i % 3 === 0 ? artists[0]._id : undefined })))).length);

await step('expenses', async () => (await Expense.insertMany(Array.from({ length: 8 }, (_, i) => ({
  employeeId: i < 5 ? artists[0]._id : drivers[0]._id, bookingId: bookings[i % bookings.length]?._id, category: pick(['food', 'travel', 'fuel', 'materials', 'stay'], i),
  amount: [180, 640, 1250, 2400, 3500, 220, 980, 1500][i], date: at(-i, 13), status: pick(['pending', 'verified', 'pending', 'rejected'], i),
  description: pick(['Lunch at venue', 'Auto fare from Edappally to Maradu', 'Diesel — Innova KL-07-CU-4521', 'Lashes and pins', 'Hotel stay near the venue'], i),
})))).length);

await step('collections', async () => (await Collection.insertMany(Array.from({ length: 6 }, (_, i) => ({
  bookingId: bookings[i]?._id, employeeId: artists[i % 3]._id, amount: [38250, 15300, 21250, 5525, 40000, 12500][i], date: at(-i, 18),
  paymentMode: pick(['cash', 'upi', 'bank_transfer'], i), status: pick(['pending', 'verified'], i),
})))).length);

await step('notifications', async () => {
  const rows = [];
  for (const [appRole, u] of Object.entries(users)) {
    rows.push(
      { recipient: u._id, type: 'booking_created', title: 'New booking confirmed', body: `${BRIDES[0]} — Bridal Makeup on ${dayKey(3)} at ${PLACES[0]}`, link: '/booking/requests', read: false },
      { recipient: u._id, type: 'lead_followup', title: 'Follow-up due today', body: `Call ${BRIDES[5]} back about the reception package (₹25,000).`, link: '/sales/leads', read: appRole !== 'sales' },
      { recipient: u._id, type: 'general', title: 'Expense approved', body: 'Your travel claim of ₹640 was approved.', read: true },
    );
  }
  return (await Notification.insertMany(rows)).length;
});

await step('portfolio', async () => {
  const me = artists[0];
  // 12 photos and videos on 6 of her 8 finished works: the other 2 show under "Still to add"
  const done = bookings.filter((b) => b.status === 'completed').slice(0, 6);
  const items = Array.from({ length: 12 }, (_, i) => ({
    source: 'dropbox', origin: 'link', status: i === 10 ? 'submitted' : i === 11 ? 'returned' : 'published',
    link: `https://www.dropbox.com/scl/fi/shots-test-${i}/look-${i + 1}.mp4?dl=0`, fileUrl: picture(i).replace('look-', `item-${i}-look-`), fileName: `look-${i + 1}.${i % 3 ? 'jpg' : 'mp4'}`,
    title: `${pick(['Bridal', 'Reception', 'Engagement', 'Haldi'], i)} look — ${pick(BRIDES, i).split(' ')[0]}`,
    mediaType: i % 3 ? 'image' : 'video', contentType: i % 3 ? 'image' : 'video', thumbUrl: picture(i), portfolioThumbUrl: picture(i),
    bookingId: done[i % done.length]._id, artistIds: [me._id], publishedDate: at(-1 - i, 19),
    workDay: dayKey(-1 - i), addedBy: users.artist._id, addedByName: me.name, creditSource: 'artist', look: i % 4 ? 'full' : 'part',
  }));
  return (await PortfolioItem.insertMany(items)).length;
});

await step('client reviews', async () => (await Review.insertMany(Array.from({ length: 4 }, (_, i) => ({
  token: crypto.randomBytes(12).toString('hex'), booking: bookings[i]?._id, brideName: pick(BRIDES, i), weddingDate: at(-4 + i, 9),
  artistName: artists[0].name, artistNames: [artists[0].name], primaryArtistId: artists[0]._id, artistIds: [artists[0]._id],
  status: 'submitted', submittedAt: at(-3 + i, 20), overall: 5 - (i % 2), makeup: 5, hair: 4, recommend: true, bookAgain: true,
  likedMost: 'The makeup stayed fresh through the whole reception, and she listened to exactly what I wanted.',
  testimonial: i % 2 ? '' : 'Absolutely loved my bridal look — natural, glowing and it photographed beautifully. Thank you Team N!',
})))).length);

await step('head reviews', async () => (await ArtistWorkReview.insertMany(Array.from({ length: 3 }, (_, i) => ({
  kind: 'head', bookingId: bookings[i]?._id, artistId: artists[0]._id, byUser: users.artistHead._id, byEmployee: headEmp._id, byName: staffNames.artist_head,
  ratings: { overall: 4 + (i % 2) }, note: 'Clean base and even skin; blend the jawline a little more in daylight.',
})))).length);

await step('consultations', async () => (await Consultation.insertMany(Array.from({ length: 5 }, (_, i) => ({
  stylistId: users.stylist._id, scheduledAt: at(i - 1, 11 + i), endsAt: at(i - 1, 12 + i), status: i === 0 ? 'Completed' : 'Scheduled',
  mode: i % 2 ? 'Video' : 'In-person', meetingProvider: i % 2 ? 'Google Meet' : '', clientName: pick(BRIDES, i + 3), title: 'Bridal look consultation',
  createdBy: users.stylist._id, createdByName: staffNames.stylist,
})))).length);

fs.writeFileSync(path.join(AUTH_DIR, 'ids.json'), JSON.stringify({ booking1: String(bookings.find((b) => b.status !== 'completed')?._id ?? ''), artist1: String(artists[0]._id) }, null, 2));
console.log(`• Seeded ${ROLES.length} test users (${USERS_FILE.replace(process.cwd() + '/', '')}) and sample data:\n  ${report.join('\n  ')}`);
await mongoose.disconnect();
