extends GameTestCase

## Role is the account type, and the game is student-only:
##
##   0 student · 1 teacher · 2 coordinator · 3 admin
##
## Anything else — missing, unreadable, or a value this build does not know — is
## unknown, and unknown must never open the game. Before Phase F, 2 meant
## "pending"; now it means coordinator, so a stale default of 2 would have quietly
## turned a broken profile into a staff account (or, worse, let one play).

func run() -> void:
	var original_role := FirebaseManager.Role
	var original_username := FirebaseManager.Username
	var original_email := FirebaseManager.Email

	# Studied: only role 0 is a student, and a student is never staff.
	FirebaseManager.Role = FirebaseManager.ROLE_STUDENT
	check(Global.is_student_account(), "role 0 is a student account")
	check(not Global.is_staff_account(), "role 0 is not staff")

	# The three staff types are blocked from the game but recognised as staff.
	for role in [FirebaseManager.ROLE_TEACHER, FirebaseManager.ROLE_COORDINATOR, FirebaseManager.ROLE_ADMIN]:
		FirebaseManager.Role = role
		check(not Global.is_student_account(), "role %d is not a student" % role)
		check(Global.is_staff_account(), "role %d is staff" % role)

	# Unknown stays unknown: it is neither a student nor staff, so the account gate
	# is what handles it.
	for unknown in [FirebaseManager.ROLE_UNKNOWN, 7, 99]:
		FirebaseManager.Role = unknown
		check(not Global.is_student_account(), "role %d is not a student" % unknown)
		check(not Global.is_staff_account(), "role %d is not staff" % unknown)

	# parse_data maps the document; a missing Role must not fall back to a number
	# that is now a real account type.
	FirebaseManager.parse_data({"Role": FirebaseManager.ROLE_COORDINATOR})
	eq(FirebaseManager.Role, FirebaseManager.ROLE_COORDINATOR, "parse_data keeps Role 2")
	eq(FirebaseManager.TeacherID.size(), 0, "a coordinator has no class list")

	FirebaseManager.parse_data({})
	eq(FirebaseManager.Role, FirebaseManager.ROLE_UNKNOWN, "a profile without Role is unknown")
	check(not Global.is_student_account(), "a profile without Role cannot play the game")

	FirebaseManager.parse_data({"Role": 0, "TeacherID": ["teacher_a"]})
	eq(FirebaseManager.Role, 0, "parse_data keeps Role 0")
	eq(FirebaseManager.TeacherID.size(), 1, "a student keeps their class list")

	# Put the singleton back the way the rest of the process expects it.
	FirebaseManager.Role = original_role
	FirebaseManager.Username = original_username
	FirebaseManager.Email = original_email
