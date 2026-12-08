#include "validate.h"
using namespace OutputValidator;

inline const std::regex CHARS("[#.]*", REGEX_OPTIONS);
Integer h = 0;
Integer w = 0;
std::vector<std::string> grid;

void parseAndVerify(InputStream& in, std::string_view who, Verdict onError) {
	std::vector<std::string> ans = in.strings(h, CHARS, w, w + 1, NEWLINE);
	in.newline();
	in.eof();

	Integer water = 0;
	Integer remain = 0;
	for (Integer y = 0; y < h; y++) {
		for (Integer x = 0; x < w; x++) {
			water += grid[y][x] == '.';
			remain += ans[y][x] == '.';
			if (grid[y][x] == '#' && ans[y][x] == '.') {
				juryOut << who << ": position " << x+1 << " " << y+1 << " invalid (changed # to .)" << onError;
			}
			if (ans[y][x] == '#') {
				Integer adjacent_water = 0;
				if (y > 0 && ans[y-1][x] == '.') adjacent_water++;
				if (x > 0 && ans[y][x-1] == '.') adjacent_water++;
				if (y + 1 < h && ans[y+1][x] == '.') adjacent_water++;
				if (x + 1 < w && ans[y][x+1] == '.') adjacent_water++;
				if (adjacent_water > 1) {
					juryOut << who << ": position" << x+1 << " " << y+1 << " invalid (surrounded by " << adjacent_water << " water)" << onError;
				}
			}
		}
	}
	Integer required = (water + 3) / 4;
	if (remain < required) {
		juryOut << who << ": not enough water reamining (needed: " << required << ", got: " << remain << ")" << onError; 
	}
}

int main(int argc, char **argv) {
	OutputValidator::init(argc, argv);

	h = testIn.integer();
	w = testIn.integer();
	grid = testIn.strings(h, NEWLINE);

	parseAndVerify(juryAns, "jury", FAIL);
	parseAndVerify(teamAns, "team", WA);
	return AC;
}
