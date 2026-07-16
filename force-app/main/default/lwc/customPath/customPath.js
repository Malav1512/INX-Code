import { LightningElement, api } from 'lwc';

export default class CustomPath extends LightningElement {
    @api stageList = [];
    @api currentStage;
    @api canChangeToClosed = false;   // ← comes from parent

    get computedStages() {
        const currentIndex = this.stageList.indexOf(this.currentStage);

        return this.stageList.map((label, index) => {
            let className = 'slds-path__item';
            if (index < currentIndex) className += ' slds-is-complete';
            else if (index === currentIndex) className += ' slds-is-current slds-is-active';
            else className += ' slds-is-incomplete';

            const isClosedStage = ['Closed - Won', 'Closed - Lost'].includes(label);
            const canClick = this.canChangeToClosed && isClosedStage;

            return {
                label,
                value: label,
                className,
                style: canClick ? 'cursor: pointer;' : 'cursor: default; pointer-events: none;'
            };
        });
    }

    handleStepClick(event) {
        const value = event.currentTarget.dataset.value;
        console.log('✅ Step clicked:', value);   // ← This will now print

        if (!this.canChangeToClosed || !['Closed - Won', 'Closed - Lost'].includes(value)) {
            console.log('Click ignored - not allowed');
            return;
        }

        this.currentStage = value;   // instant visual update
        this.dispatchEvent(new CustomEvent('stagechange', { detail: { value } }));
    }
}