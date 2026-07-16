User u1 = [SELECT Id, Username FROM User WHERE Username = 'enduser@invixium.1781274787158.com' LIMIT 1];
System.setPassword(u1.Id, 'SecurePass9988#');
System.debug('Password set for ' + u1.Username + ' to: SecurePass9988#');

User u2 = [SELECT Id, Username FROM User WHERE Username = 'amc.partner@invixium.1781271673034.com' LIMIT 1];
System.setPassword(u2.Id, 'SecurePass9988#');
System.debug('Password set for ' + u2.Username + ' to: SecurePass9988#');
