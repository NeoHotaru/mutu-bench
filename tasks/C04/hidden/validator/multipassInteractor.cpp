#include "validate.h"
#include <tuple>
using namespace std;

constexpr Integer L = 2026;

constexpr Real MIN_DENSITY = 0.2;
constexpr Real MAX_DENSITY = 0.9;
// Returns max block in a and b, that start and end with '1'
// have 1-density [MIN_DENSITY, MAX_DENSITY]
// and remain intact cyclically
Integer destroyBlocks(const string& sa, const string& sb, int ra, int rb) {
    function<char(int)> a = [&](int i) { return sa[(ra + i) % sa.length()]; };
    function<char(int)> b = [&](int i) { return sb[(rb + i) % sb.length()]; };

    int mx = 0;
    for (int it=0; it<2; it++) {
        int r = -1;
        int cnt = 1;
        for (int i=0; i<L; i++) if (a(i) == '1') {
            if (r < i) {
                cnt = 1, r = i+1;
            }
            while (r < i+L) {
                if (a(r) == '0') {
                    if (b(r) == '1') {
                        i = r;
                        break;
                    }
                } else {
                    cnt++;
                    Real dens = cnt / (Real)(r-i+1);
                    if (MIN_DENSITY <= dens && dens <= MAX_DENSITY) mx = max(mx, r-i+1);
                }
                r++;
            }
            cnt--;
        }
        swap(a, b);
    }
    return mx;
}

// We are not using FFT because lazy + not necessary O(n^2)
Integer minCollisions(const string& sa, const string& sb) {
    function<char(int)> a = [&](int i) { return sa[i % sa.length()]; };
    function<char(int)> b = [&](int i) { return sb[i % sb.length()]; };

    int mn = 1e9;
    int ans = -1;
    for (int rot=0; rot<ssize(sb); rot++) {
        int cnt = 0;
        for (int i=0; i<2026; i++) {
            cnt += a(i) != b(rot+i);
        }
        if (cnt < mn) mn = cnt, ans = rot;
    }
    return ans;
}

// All pulses lie on one residue class modulo stride, also across a period boundary.
struct PulseGrid {
    int stride, offset;
};

PulseGrid pulseGrid(const string& s) {
    int stride = s.size();
    auto pos = s.find('1');
    if (pos == string::npos) return {1, 0};
    int first = pos;
    for (int i = first + 1; i < ssize(s); ++i) {
        if (s[i] == '1') stride = gcd(stride, i - first);
    }
    return {stride, first % stride};
}

// Leave a long prefix of the shorter sender's first copy intact on its pulse
// grid, subject to flipping a later bit in that same copy. This gives a
// prefix-based decoder a plausible but corrupted choice of collision slots.
pair<int, int> preservePrefix(const string& sa, const string& sb, int payloadLength, UInteger trial) {
    int n = sa.size(), m = sb.size(), half = n / 2;
    auto a = pulseGrid(sa), b = pulseGrid(sb);
    int lanes = b.stride / gcd(a.stride, b.stride);
    int lane = trial % (lanes + 1); // The last trial in each cycle allows every lane.
    vector<int> zeros;
    for (int i = a.offset; i < half; i += a.stride) {
        if (sa[i] == '0') zeros.push_back(i);
    }

    // In a systematic frame, slots left over after reserving the payload
    // bound the prefix length. Once it fits, diversify which lane collides.
    int slots = (half + a.stride - 1 - a.offset) / a.stride;
    int overhead = max(0, slots - payloadLength);
    string other = sb + sb + sb; // n <= m
    array<int, 3> best{-1, 0, 0};
    pair<int, int> rotations{0, 0};
    for (int d = 0; d < m; ++d) {
        bool preferred = lane == lanes || (d + a.offset + lane * a.stride) % b.stride == b.offset;
        // In the first n received bits, source coordinate i sees sb[d+i]
        // if i >= ra, or sb[d+i+n] if i < ra (indices modulo m).
        auto direct = [&](int i) { return other[d+i] == '1'; };
        auto wrapped = [&](int i) { return other[d+i+n] == '1'; };
        auto consider = [&](int hit, int cut) {
            int clean = (hit - a.offset) / a.stride;
            array<int, 3> score{min(clean, overhead), preferred, clean};
            if (score > best) {
                best = score;
                rotations = {cut, (d + cut) % m};
            }
        };
        auto split = find_if(zeros.begin(), zeros.end(), wrapped);
        if (split == zeros.end()) {
            // The wrapped part is clean. Leave just the last direct hit exposed.
            auto hit = find_if(zeros.rbegin(), zeros.rend(), direct);
            if (hit != zeros.rend()) consider(*hit, *hit);
        } else {
            // Cutting after the first wrapped hit exposes it. Cutting at it
            // gives the longest possible prefix that avoids that hit.
            consider(*split, half);
            auto hit = find_if(split, zeros.end(), direct);
            if (hit != zeros.end()) consider(*hit, *split);
        }
    }
    return rotations;
}

int main(int argc, char **argv) {
	OutputValidator::init(argc, argv);
	Multipass::init();
	using namespace OutputValidator;
	using namespace Multipass;

    if (pass == 0) testIn.expectString("Alice");
    if (pass == 1) testIn.expectString("Bob");
    if (pass == 2) testIn.expectString("Carol");
	testIn.newline();

    string s1 = juryAns.string();
    string s2 = juryAns.string();
    string strategy = juryAns.string();
	if (pass == 0) {
		string sa = teamAns.string(regex("[01]*"), 1, L+1);
        teamAns.newline();
		teamAns.eof();
		
		nextpass << "Bob" << endl << s2 << endl;
		nextstate << sa << endl;
		NEXT();
	}
	else if (pass == 1) {
		string sb = teamAns.string(regex("[01]*"), 1, L+1);
        teamAns.newline();
		teamAns.eof();

		string sa = prevstate.string();

		string s(L, '.');
		Integer ra;
		Integer rb;
        if (strategy == "random") {
            Integer seed = juryAns.integer();
            Random::seed(seed);
            ra = Random::integer(0, sa.length());
            rb = Random::integer(0, sb.length());
        } else if (strategy == "fixed") {
            ra = juryAns.integer(0, L);
            rb = juryAns.integer(0, L);
        } else if (strategy == "lastpulse") {
            ra = juryAns.integer(0, L);
            Integer tick = juryAns.integer(0, L);
            auto last = sb.rfind('1');
            rb = 0;
            if (last != string::npos) {
                Integer period = sb.size();
                rb = (static_cast<Integer>(last) + period - tick % period) % period;
            }
        } else if (strategy == "destroyblocks") {
            int best = L+1;
            vector<array<Integer, 2>> rotations;
            for (int r1=0; r1<ssize(sa); r1++) {
                for (int r2=0; r2<ssize(sb); r2++) {
                    rotations.push_back({r1, r2});
                }
            }
            Random::shuffle(rotations);
            // 50000 candidates since check runs in O(2026)
            rotations.resize(min<int>(ssize(rotations), 50000));
            for (auto [r1, r2] : rotations) {
                int val = destroyBlocks(sa, sb, r1, r2);
                if (val < best) best = val, ra = r1, rb = r2;
            }
        } else if (strategy == "mincollisions") {
            ra = 0;
            rb = minCollisions(sa, sb);
        } else if (strategy == "preserveprefix") {
            Integer trial = juryAns.integer();
            if (sa.size() <= sb.size()) {
                tie(ra, rb) = preservePrefix(sa, sb, s1.size(), trial);
            } else {
                tie(rb, ra) = preservePrefix(sb, sa, s2.size(), trial);
            }
        } else {
            juryOut << "Oh no, strategy " << strategy << " unknown!" << FAIL;
        }

		for(Integer i = 0; i < L; i++){
			Integer x = sa[(ra + i) % sa.length()] - '0';
			Integer y = sb[(rb + i) % sb.length()] - '0';
			s[i] = (x|y) + '0';
		}
		nextpass << "Carol" << endl << s << endl;
		NEXT();
	}
	else if (pass == 2) {
		string decA = teamAns.string();
        teamAns.newline();
		string decB = teamAns.string();
        teamAns.newline();
		teamAns.eof();
		if(s1 != decA) juryOut << "correct a: " << s1 << " output: " << decA << WA;
		if(s2 != decB) juryOut << "correct b: " << s2 << " output: " << decB << WA;
		juryOut << "Ok!" << AC;
	}
	judgeAssert(false, "didn't start new pass or give verdict");
}
