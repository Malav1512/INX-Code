import { LightningElement, api } from 'lwc';

export default class KnowledgeFAQItem extends LightningElement {
    @api faq = {
        question: 'How do I activate a new license?',
        answer: 'To activate a new license, go to the Licenses tab and click on "Add New License". Enter your license key and follow the prompts.',
        category: 'Licenses'
    };

    isOpen = false;

    get iconName() {
        return this.isOpen ? 'utility:chevronup' : 'utility:chevrondown';
    }

    toggleAccordion() {
        this.isOpen = !this.isOpen;
    }
}
