/**
 * @description Helper class to automatically set Contact_Status__c to 'Active' 
 *              for Contacts that are currently 'In Active' when they are referenced.
 */
public with sharing class ContactReferenceHelper {
    public static void activateContacts(Set<Id> contactIds) {
        if (contactIds == null || contactIds.isEmpty()) {
            return;
        }

        // Query only contacts that are currently 'In Active'
        List<Contact> contactsToActivate = [
            SELECT Id, Contact_Status__c 
            FROM Contact 
            WHERE Id IN :contactIds 
              AND Contact_Status__c = 'In Active'
        ];

        if (!contactsToActivate.isEmpty()) {
            for (Contact c : contactsToActivate) {
                c.Contact_Status__c = 'Active';
            }
            Database.update(contactsToActivate, false);
        }
    }
}