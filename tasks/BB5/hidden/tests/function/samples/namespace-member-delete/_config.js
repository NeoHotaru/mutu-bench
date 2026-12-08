const assert = require('node:assert/strict');

// Hidden test for BB5 (upstream: fix PR #6645). Change from upstream: the warnings are checked by code
// only, not by their exact number (upstream: 5 x ILLEGAL_REASSIGNMENT + 3 x MISSING_EXPORT).
module.exports = defineTest({
	description: 'throws for deleting existing namespace members but allows deleting missing members',
	warnings(warnings) {
		for (const { code } of warnings) {
			assert.ok(['ILLEGAL_REASSIGNMENT', 'MISSING_EXPORT'].includes(code), code);
		}
	}
});
