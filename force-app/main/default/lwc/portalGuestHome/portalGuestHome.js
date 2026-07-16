import { LightningElement, track, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import getKnowledgeData from '@salesforce/apex/KnowledgeController.getKnowledgeData';
import IXM_WEB_HERO_BANNER from '@salesforce/resourceUrl/ixm_web_hero_banner';

import { resolveFeatureIconUrl } from 'c/featureIcons';
import check_icon from '@salesforce/resourceUrl/check_icon';
import IXMWEBHelpImage from '@salesforce/resourceUrl/IXMWEBHelpImage';
import ProtalOpenBook from '@salesforce/resourceUrl/ProtalOpenBook';

export default class PortalGuestHome extends NavigationMixin(LightningElement) {
    @track allModules = [];
    @track allUpdates = [];
    @track isLoading = true;
    @track checkIconUrl = check_icon;
    webHelpImage = IXMWEBHelpImage;
    openbookImage = ProtalOpenBook;

    connectedCallback() {
        this._scrollKbHandler = () => {
            this.scrollToKnowledgeBase();
        };
        document.addEventListener('scrolltokb', this._scrollKbHandler);
    }

    disconnectedCallback() {
        if (this._scrollKbHandler) {
            document.removeEventListener('scrolltokb', this._scrollKbHandler);
        }
    }

    heroBannerUrl = IXM_WEB_HERO_BANNER;

    @wire(getKnowledgeData)
    wiredKnowledge({ error, data }) {
        this.isLoading = true;
        if (data) {
            this.allModules = data.modules || [];
            this.allUpdates = data.updates || [];
            this.isLoading = false;
        } else if (error) {
            console.error('Error loading Knowledge data:', error);
            this.allModules = [];
            this.allUpdates = [];
            this.isLoading = false;
        }
    }

    get hasModules() {
        return this.allModules && this.allModules.length > 0;
    }

    get modulesList() {
        return this.allModules.map(mod => {
            const isActive = this.activeTab === mod.API_Name__c;
            const themeClass = mod.Theme_Color__c ? `theme-${mod.Theme_Color__c}` : '';
            
            return {
                ...mod,
                cardClass: isActive ? `tab-card active-card ${themeClass}` : `tab-card ${themeClass}`,
                iconCircleClass: `icon-circle ${mod.Icon_Color__c || 'icon-orange'}`,
                iconClass: `category-icon-svg ${mod.Icon_Color__c || 'icon-orange'}`,
                isCustomIcon: true,
                customIconUrl: resolveFeatureIconUrl(mod.Icon__c)
            };
        });
    }

    handleLogin() {
        this[NavigationMixin.Navigate]({
            type: 'comm__loginPage',
            attributes: {
                actionName: 'login'
            }
        });
    }

    handleCardClick(event) {
        const moduleId = event.currentTarget.dataset.id;
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Knowledge_Management__c'
            },
            state: {
                c__tab: moduleId
            }
        });
    }

    scrollToKnowledgeBase() {
        const kbSection = this.template.querySelector('[data-id="kb-section"]');
        if (kbSection) {
            kbSection.scrollIntoView({ behavior: 'smooth', block: 'start' });
        }
    }

    handleDownloadNow() {
        // Navigate to the Downloads section of the Knowledge Base
        // For guest users, this scrolls to KB. For a direct download link, 
        // this can be replaced with a specific URL.
        this.scrollToKnowledgeBase();
    }

    handleOpenManual() {
        // Navigate to Knowledge Base - this can be updated with a direct manual link
        this.scrollToKnowledgeBase();
    }
}