import { LightningElement, api } from 'lwc';
import { resolveFeatureIconUrl } from 'c/featureIcons';

export default class KnowledgeCategoryCard extends LightningElement {
    @api category = {
        title: 'FAQs',
        subtitle: '8 articles',
        icon: 'utility:questions',
        theme: 'orange',
        active: false
    };

    get iconClass() {
        return `icon-circle icon-${this.category.theme}`;
    }

    get isCustomIcon() {
        return this.category.icon && !this.category.icon.startsWith('utility:');
    }

    get customIconUrl() {
        return resolveFeatureIconUrl(this.category.icon);
    }

    get cardClass() {
        return this.category.active ? 'category-card active-card' : 'category-card';
    }

    handleCardClick() {
        this.dispatchEvent(new CustomEvent('selectcategory', {
            detail: this.category.title
        }));
    }
}